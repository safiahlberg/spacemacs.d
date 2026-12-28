;; -*- mode: emacs-lisp; lexical-binding: t -*-

;; ---------------------------------------
;; General Configuration changes
;; ---------------------------------------

;; Use spaces instead of tabs for indentation (globally)
(setq-default indent-tabs-mode nil)

;; YAML mode overrides the global setting, so force spaces
(add-hook 'yaml-mode-hook (lambda () (setq indent-tabs-mode nil)))

;; ---------------------------------------
;; Line numbers
;; native line numbers taking up lots of space?
(setq-default display-line-numbers-width nil)
;; ---------------------------------------

;; ---------------------------------------
;; Searching
;; replace / search with helm-swoop in Evil normal state
(evil-global-set-key 'normal "/" 'helm-swoop)
;;
;; ---------------------------------------

;; ---------------------------------------
;; Evil escape
(setq-default evil-escape-key-sequence "jk")
;;
;; ---------------------------------------

;; Set window size
(setq resize-factor-small 0.80)
(setq resize-factor-big 0.50)
;; Monitors wider than the laptop panel get the half-width treatment; the
;; panel itself gets `resize-factor-small'.  Either way the frame is flush
;; with the right-hand edge of the work area
(setq width-breakpoint 1920)

(defun safi/resize-frame (&optional frame)
  "Size and position FRAME to fit the monitor it is currently displayed on.
Uses `frame-monitor-workarea' rather than `display-pixel-width' and
`display-pixel-height', which on X11 report the bounding box of every
monitor combined instead of the one the frame is on.

Also called from `display-monitors-changed-functions', which passes the
affected terminal rather than a frame, so a non-frame argument is ignored."
  (interactive)
  (let ((frame (if (framep frame) frame (selected-frame))))
    (when (display-graphic-p frame)
      ;; A maximized or fullscreen frame has WM-owned geometry, which makes
      ;; `set-frame-width' and friends silently do nothing.  The window manager
      ;; then restores the pre-maximize geometry asynchronously, so wait for
      ;; that to land before applying our own or it is simply overwritten
      (when (frame-parameter frame 'fullscreen)
        (set-frame-parameter frame 'fullscreen nil)
        (sit-for 0.5))
      (pcase-let* ((`(,monitor-x ,monitor-y ,monitor-width ,monitor-height)
                    (frame-monitor-workarea frame))
                   (outer-size (alist-get 'outer-size (frame-geometry frame)))
                   ;; The title bar, window-manager borders and scroll bar sit
                   ;; outside the text area but inside the work area, so measure
                   ;; what this WM actually draws instead of guessing at it.
                   ;; Taking both halves from the same snapshot keeps the
                   ;; difference right even when the geometry is momentarily
                   ;; stale after an earlier resize
                   (chrome-width (- (car outer-size) (frame-text-width frame)))
                   (chrome-height (- (cdr outer-size) (frame-text-height frame)))
                   (wide (> monitor-width width-breakpoint))
                   (resize-factor (if wide resize-factor-big resize-factor-small))
                   (outer-width (round (* monitor-width resize-factor)))
                   ;; Size in pixels, so the frame fills the work area exactly
                   ;; rather than to the nearest whole character cell
                   (frame-resize-pixelwise t))
        ;; Set both dimensions in one call.  Under X11 a resize is a request to
        ;; the window manager: the frame keeps reporting its old size until the
        ;; ConfigureNotify comes back, so a `set-frame-width' issued right after
        ;; `set-frame-height' recomputes from the stale height and cancels it out
        (set-frame-size frame
                        (- outer-width chrome-width)
                        (- monitor-height chrome-height)
                        t)
        ;; Right-align: the leftover strip is on the left, where it does not
        ;; sit between the text and the edge of the screen
        (set-frame-position frame
                            (+ monitor-x (- monitor-width outer-width))
                            monitor-y)))))

;; Re-run when a monitor is plugged in, removed, rotated or changes resolution
(add-hook 'display-monitors-changed-functions #'safi/resize-frame)

;; Nothing may resize the frame behind our back afterwards.  `dotspacemacs-
;; default-font' asks for Fira Code at :size 12.0, a *point* size: early in
;; startup that resolves to a 16px cell and only settles on 15px once the
;; display DPI is known.  With the default value that font change triggers an
;; implied resize which keeps the line and column count and shrinks the frame
;; by the ratio of the two cell sizes - about 5% short in each direction
(setq frame-inhibit-implied-resize t)

;; Resize once Emacs goes idle rather than here.  `dotspacemacs/user-config'
;; runs while the font is still being resolved, so `frame-char-height' returns
;; 20 at this point and 19 a moment later, and the frame ends up sized for a
;; character cell it is not using
(when window-system
  (run-with-idle-timer 0.5 nil #'safi/resize-frame))

;; ---------------------------------------
;;
;; Evil Safe Lisp Structural Editing
;;
;; https://www.spacemacs.org/layers/+lang/racket/README.html#structurally-safe-editing
;; ---------------------------------------
(spacemacs/toggle-evil-safe-lisp-structural-editing-on-register-hooks)

;; ---------------------------------------
;;
;; Org publish
;;
;; https://orgmode.org/worg/org-tutorials/org-publish-html-tutorial.html
;; ---------------------------------------
(require 'ox-publish)
(setq org-publish-project-alist
      '(
        ("org-notes"
         :base-directory "~/Documents/org-roam/"
         :base-extension "org"
         :publishing-directory "~/public_html/"
         :recursive t
         :publishing-function org-html-publish-to-html
         :headline-levels 4
         :auto-preamble t
         )
        ("org-static"
         :base-directory "~/Documents/org-roam/"
         :base-extension "css\\|js\\|png\\|jpg\\|gif\\|pdf\\|mp3\\|ogg\\|swf"
         :publishing-directory "~/public_html/"
         :recursive t
         :publishing-function org-publish-attachment
         )
        ("org"
         :components ("org-notes" "org-static"))
        ))

;; ---------------------------------------
;; Helm Descbinds
;; Recent release of helm-descbinds package breaks which-key menu
;; Remove helm-discbinds-mode from helm mode hook to avoid activating
;; https://github.com/syl20bnr/spacemacs/issues/16276
(remove-hook 'helm-mode-hook 'helm-descbinds-mode)
;; ---------------------------------------

;; ---------------------------------------
;; Clojure format on save
;; Format buffer on save using CIDER (only when REPL is connected)
(defun my/cider-format-buffer-if-connected ()
  "Format buffer with CIDER if a REPL is connected."
  (when (and (bound-and-true-p cider-mode)
             (cider-connected-p))
    (cider-format-buffer)))

(add-hook 'clojure-mode-hook
          (lambda ()
            (add-hook 'before-save-hook #'my/cider-format-buffer-if-connected nil 'local)))
;; ---------------------------------------


;; ---------------------------------------
;; Trying to cure jump to Lisp mode
;;
(with-eval-after-load 'smartparens
  (defun my/sp-return-to-normal (&rest _)
    (when (and (bound-and-true-p evil-local-mode)
               (not (evil-normal-state-p)))
      (evil-normal-state)))

  (advice-add 'sp-forward-slurp-sexp  :after #'my/sp-return-to-normal)
  (advice-add 'sp-backward-slurp-sexp :after #'my/sp-return-to-normal)
  (advice-add 'sp-forward-barf-sexp   :after #'my/sp-return-to-normal)
  (advice-add 'sp-backward-barf-sexp  :after #'my/sp-return-to-normal))
;; ---------------------------------------

;; Add this to enable Claude
(setenv "PATH" (concat (getenv "PATH") ":/home/safi/.local/bin"))
(add-to-list 'exec-path "/home/safi/.local/bin")

;; exec-path-from-shell is not installed here - it is in no layer and not in
;; `dotspacemacs-additional-packages', so calling it raised void-function and
;; aborted the load of this file, silently skipping every form below it.
;; The PATH / exec-path lines above already do what it was wanted for.
(when (fboundp 'exec-path-from-shell-initialize)
  (exec-path-from-shell-initialize))

;; ---------------------------------------
;; Org-roam - hub navigation
;;
;; Show filetags alongside titles in the node completion list.  The default
;; `org-roam-node-display-template' is "${title}" only, so tags are invisible
;; and cannot be typed to narrow the list.  With this, `SPC a o r f' then
;; "hub" narrows to the five hub notes; "archive" shows what is retired.
(with-eval-after-load 'org-roam
  (setq org-roam-node-display-template
        (concat "${title:*} " (propertize "${tags:20}" 'face 'org-tag))))

;; Jump straight to a hub note, without needing to remember which titles
;; are hubs.  Bound under `SPC o', the prefix Spacemacs reserves for users.
(defun safi/org-roam-find-hub ()
  "Find and open one of the org-roam hub notes, tagged :hub:."
  (interactive)
  (org-roam-node-find
   nil nil
   (lambda (node) (member "hub" (org-roam-node-tags node)))))

(spacemacs/set-leader-keys "or" #'safi/org-roam-find-hub)

;; The org layer binds these in `:init', but its `:after org-roam' delays
;; `:init' too, so `u' is missing from `SPC a o r' until org-roam has loaded.
;; `org-roam-ui-mode' is autoloaded, and loads org-roam itself.
(spacemacs/set-leader-keys "aoru" #'org-roam-ui-mode)
(spacemacs/set-leader-keys-for-major-mode 'org-mode "ru" #'org-roam-ui-mode)
;; ---------------------------------------

;; ---------------------------------------
;; Haskell project roots
;;
;; Projectile only recognises a directory as a project root by a VC dir, a
;; `.projectile' file or one of `projectile-project-root-files'.  A bare
;; `*.cabal' file is none of those: the `haskell-cabal' project *type* is
;; detected by predicate only after a root has been found some other way,
;; so a cabal package that is not under git gives "not in a project" from
;; `SPC p f', and lsp-mode - which asks projectile for the root - falls back
;; to prompting for one.  `stack.yaml' is already a marker.
(with-eval-after-load 'projectile
  (add-to-list 'projectile-project-root-files "cabal.project")
  (add-to-list 'projectile-project-root-files "?*.cabal")
  ;; Keep cabal build output out of the file index.  Without this
  ;; `SPC p a' sees `dist-newstyle/.../FooSpec.dyn_o' as a second
  ;; candidate for `FooSpec.hs' (it compares names sans extension) and
  ;; prompts instead of jumping.  Only matters outside git; with a repo
  ;; the alien indexer uses `git ls-files' and honours .gitignore.
  (add-to-list 'projectile-globally-ignored-directories "dist-newstyle"))

;; The helm layer sets `projectile-completion-system' to `helm', an option
;; projectile has since removed.  Projectile now treats any function-valued
;; setting as a custom reader and calls `(helm prompt choices)', which trips
;; helm's "Initial input should be a string or nil" assertion whenever
;; projectile has to prompt.  `default' goes through `completing-read',
;; which helm-mode already takes over, so the UI is unchanged.
(with-eval-after-load 'projectile
  (setq projectile-completion-system 'default))

;; Same for project.el, the fallback lsp-mode tries when projectile has
;; nothing.  Globs are allowed here
(setq project-vc-extra-root-markers '("cabal.project" "stack.yaml" "*.cabal"))
;; ---------------------------------------

;; ---------------------------------------
;; Haskell - run only the tests for the file at point
;;
;; hspec-discover names each top-level group after its spec module minus
;; the `Spec' suffix, so `src/Removing.hs' and `test/RemovingSpec.hs' both
;; map to the hspec group "Removing".  hspec's `-m' filters on that name,
;; and cabal passes it through with `--test-options', so one command covers
;; both the source file and its spec.  Output goes to a `*compilation*'
;; buffer, so `SPC c d' / `SPC e n' jump to failing test locations.
(defun safi/haskell-test-module-name ()
  "Return the hspec group name for the current buffer's module, or nil."
  (when-let* ((file (buffer-file-name))
              (base (file-name-base file)))
    (string-remove-suffix "Spec" base)))

(defun safi/haskell-test-file ()
  "Run the hspec group belonging to the Haskell file in this buffer.
With `C-u', prompt for an extra `-m' pattern to narrow to one `it'."
  (interactive)
  (let* ((module (or (safi/haskell-test-module-name)
                     (user-error "Buffer is not visiting a file")))
         (pattern (if current-prefix-arg
                      (format "%s/%s" module
                              (read-string (format "%s/" module)))
                    module))
         (default-directory (projectile-project-root))
         (compilation-read-command nil))
    (compile (format "cabal test --test-show-details=direct --test-options='-m %s'"
                     (shell-quote-argument pattern)))))

(defun safi/haskell-test-all ()
  "Run the whole cabal test suite for the current project."
  (interactive)
  (let ((default-directory (projectile-project-root))
        (compilation-read-command nil))
    (compile "cabal test --test-show-details=direct")))

(defun safi/haskell-test-rerun-failures ()
  "Rerun only the hspec examples that failed last time."
  (interactive)
  (let ((default-directory (projectile-project-root))
        (compilation-read-command nil))
    (compile "cabal test --test-show-details=direct --test-options='--rerun'")))

;; Under the major-mode leader: `, t t' (or `SPC m t t') in any Haskell buffer.
(with-eval-after-load 'haskell-mode
  (spacemacs/declare-prefix-for-mode 'haskell-mode "mt" "tests")
  (spacemacs/set-leader-keys-for-major-mode 'haskell-mode
    "tt" #'safi/haskell-test-file
    "ta" #'safi/haskell-test-all
    "tr" #'safi/haskell-test-rerun-failures))
;; ---------------------------------------

;; ---------------------------------------
;; Codewars - scaffold a kata from the trainer page open in Firefox
;;
;; `SPC o k' scaffolds into whichever kata repo fits, widening as it goes: the
;; repo whose checkout you are in, else the one matching this project's
;; `projectile-project-type', else the one claiming the current major mode,
;; else whichever you pick.  One key for every language -- adding Java is one
;; entry in `safi/codewars-repos' plus a `.el' in that repo.
;;
;; The new solution file replaces this buffer in the current window, so
;; `SPC o k' lands you in the kata rather than in the compilation buffer.
;; That is driven by the `wrote <path>' line every repo's `new-kata.sh'
;; prints, so a new language gets it for free as long as its script prints
;; the same line -- and because that line comes before the build or test run
;; at the end of those scripts, the kata opens while the run is still going.
;;
;; The projectile tier is what makes it work from a README or a `deps.edn' in
;; a project of the right language, where no major mode would place the
;; buffer; it is skipped if projectile is not loaded, so nothing here depends
;; on it.
;;
;; Each repo's `.el' lives in the repo, not here, so it stays next to the
;; scripts it drives and travels with the checkout.  That makes it absent on a
;; machine without the repo, hence the `file-exists-p' guard when loading: a
;; missing `load' target would abort this file and silently skip every form
;; below it.  A repo that does not load leaves its command unbound and drops
;; out of the registry on its own.
;;
;; `SPC o' is the prefix Spacemacs reserves for users, as with `SPC o r' above.

(defvar safi/codewars-repos
  '(("haskell" :root "~/project/haskell/codewars"
               :file "scripts/codewars.el"
               :command codewars-new-kata
               :project-types (haskell-cabal haskell-stack)
               :modes (haskell-mode haskell-cabal-mode literate-haskell-mode))
    ("clojure" :root "~/project/clojure/codewars"
               :file "scripts/clojure-codewars.el"
               :command clojure-codewars-new-kata
               :project-types (clojure-cli lein-test lein-midje boot-clj)
               :modes (clojure-mode clojurec-mode clojurescript-mode)))
  "Kata repos `safi/codewars-new-kata' can scaffold into.

Each entry is (NAME :root DIR :file REL-EL :command SYM :project-types
TYPES :modes MODES).  REL-EL is loaded from DIR at startup and has to
define SYM as an `(interactive \"P\")' command taking a prefix argument,
the way both `codewars-new-kata' and `clojure-codewars-new-kata' do.

TYPES are `projectile-project-type' symbols and MODES major modes; both
are fallbacks for working outside the kata repo itself, and either may
be nil.  Adding a language is one entry here plus that `.el' in its
repo -- for Java, :project-types (maven gradle gradlew).")

(defun safi/codewars--available ()
  "Entries of `safi/codewars-repos' whose command actually loaded.
A repo absent from this machine leaves its command unbound, so it
simply drops out rather than erroring at the point of use."
  (seq-filter (lambda (entry) (fboundp (plist-get (cdr entry) :command)))
              safi/codewars-repos))

(defun safi/codewars--in-directory (dir)
  "The kata repo whose checkout contains DIR, or nil.
Deliberately a plain path test rather than `projectile-project-root':
this is asking whether DIR is under one specific repo, which needs no
project machinery and works in buffers projectile places nowhere."
  (seq-find (lambda (entry)
              (let ((root (expand-file-name (plist-get (cdr entry) :root))))
                (and (file-directory-p root) (file-in-directory-p dir root))))
            (safi/codewars--available)))

(defun safi/codewars--for-project-type ()
  "The kata repo matching the current project's type, or nil.
Projectile reads the type off the project's own files, so this catches
buffers no major mode would place -- a README, a `deps.edn', a dired
listing -- as long as they are in a project of the right language."
  (when (fboundp 'projectile-project-type)
    (let ((type (ignore-errors (projectile-project-type))))
      (and type
           (seq-find (lambda (entry)
                       (memq type (plist-get (cdr entry) :project-types)))
                     (safi/codewars--available))))))

(defun safi/codewars--for-major-mode ()
  "The kata repo claiming the current buffer's major mode, or nil.
The last resort before asking: a lone `.clj' in /tmp, or a scratch
buffer, is in no project at all but still says which language it is."
  (seq-find (lambda (entry)
              (apply #'derived-mode-p (plist-get (cdr entry) :modes)))
            (safi/codewars--available)))

(defun safi/codewars--ask ()
  "Ask which kata repo to scaffold into."
  (let ((available (safi/codewars--available)))
    (cond ((null available)
           (user-error "No Codewars kata repo on this machine"))
          ((null (cdr available)) (car available))
          (t (assoc (completing-read "Scaffold a kata in: "
                                     (mapcar #'car available) nil t)
                    available)))))

(defun safi/codewars--scaffolded-file (buffer root)
  "The solution file the scaffolder reported writing in BUFFER, or nil.
Every repo's `new-kata.sh' prints a `wrote <path>' block naming the
solution file first and the test file under it, relative to the repo
root, so one reader serves every language.  Nil unless BUFFER really is
a scaffold run in ROOT and the file it names is on disk.

The match needs the line's own newline: this is read from a process
filter, where output arrives in arbitrary chunks and a bare `$' would
happily match a path torn in half at the end of one."
  (when (buffer-live-p buffer)
    (with-current-buffer buffer
      (and (file-in-directory-p default-directory root)
           (save-excursion
             (goto-char (point-min))
             (when (re-search-forward "^wrote \\([^ \t].*?\\)[ \t]*\n" nil t)
               (let ((file (expand-file-name (match-string 1) root)))
                 (and (file-exists-p file) file))))))))

(defun safi/codewars--open-when-scaffolded (root)
  "Arrange for the next scaffold run in ROOT to open its solution file.
The scaffolders run under `compile', so the files do not exist yet when
the command returns.  This watches the output instead of the exit
status and visits the solution in the window `SPC o k' was pressed in,
leaving the compilation buffer where `compile' put it.

Watching the output rather than waiting for the process is the point:
both scripts print their `wrote' block as soon as the files are on
disk, then go on to build (Haskell) or run the kata's tests (Clojure).
Those take a second or two and cannot fail informatively -- the Clojure
run is red by design -- so there is nothing to wait for.  The kata
opens straight away and the build or test run carries on behind it.

`find-file' is deferred to a timer rather than called here: this runs
inside a process filter, and visiting a Haskell or Clojure file can
start a language server, which has no business happening mid-filter.

One shot: whichever hook fires first tears down both, so a run that
dies before writing anything -- no trainer tab open, say -- leaves
nothing installed."
  (let ((window (selected-window)))
    (letrec ((cleanup (lambda ()
                        (remove-hook 'compilation-filter-hook watch)
                        (remove-hook 'compilation-finish-functions give-up)))
             (watch (lambda ()
                      (let ((file (safi/codewars--scaffolded-file
                                   (current-buffer) root)))
                        (when file
                          (funcall cleanup)
                          (run-at-time
                           0 nil
                           (lambda ()
                             (when (window-live-p window)
                               (with-selected-window window
                                 (find-file file)))))))))
             (give-up (lambda (_buffer _status) (funcall cleanup))))
      (add-hook 'compilation-filter-hook watch)
      (add-hook 'compilation-finish-functions give-up))))

;;;###autoload
(defun safi/codewars-new-kata (&optional ask)
  "Scaffold the Codewars kata open in Firefox into whichever kata repo fits.

Tried in order: the repo whose checkout this buffer is in; the repo
matching the current project's `projectile-project-type'; the repo
claiming the current major mode; failing all three, whichever you pick.
Each tier reaches further than the last, so this works from inside the
kata repo, from any project in that language, and from a stray file or
scratch buffer in it.

With a prefix argument ASK, the chosen repo's own command prompts for
the kata URL and name rather than reading the trainer tab open in
Firefox.

The new solution file is opened in this window as soon as the
scaffolder has written it, without waiting for the build or test run
that follows; that stays in the compilation buffer."
  (interactive "P")
  (let* ((entry (or (safi/codewars--in-directory default-directory)
                    (safi/codewars--for-project-type)
                    (safi/codewars--for-major-mode)
                    (safi/codewars--ask)))
         (command (plist-get (cdr entry) :command))
         (root (expand-file-name (plist-get (cdr entry) :root))))
    (message "Codewars: scaffolding into the %s kata repo" (car entry))
    (safi/codewars--open-when-scaffolded root)
    (funcall command ask)))

(dolist (entry safi/codewars-repos)
  (let* ((root (expand-file-name (plist-get (cdr entry) :root)))
         (el (expand-file-name (plist-get (cdr entry) :file) root)))
    (when (file-exists-p el)
      (load el nil t))))

(spacemacs/set-leader-keys "ok" #'safi/codewars-new-kata)
;; ---------------------------------------
