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
  (add-to-list 'projectile-project-root-files "?*.cabal"))

;; Same for project.el, the fallback lsp-mode tries when projectile has
;; nothing.  Globs are allowed here
(setq project-vc-extra-root-markers '("cabal.project" "stack.yaml" "*.cabal"))
;; ---------------------------------------
