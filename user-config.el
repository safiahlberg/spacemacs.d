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
(setq resize-factor-small 0.90)
(setq resize-factor-big 0.50)
(setq width-breakpoint 1440)
(setq pos-adjustment 6)
(setq height-adjustment 4)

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
        (sit-for 0.2))
      (pcase-let* ((`(,monitor-x ,monitor-y ,monitor-width ,monitor-height)
                    (frame-monitor-workarea frame))
                   (wide (> monitor-width width-breakpoint))
                   (resize-factor (if wide resize-factor-big resize-factor-small))
                   (resized-height (- (/ monitor-height (frame-char-height frame))
                                      height-adjustment))
                   (resized-width (round (* (- (/ monitor-width (frame-char-width frame))
                                               pos-adjustment)
                                            resize-factor))))
        (set-frame-height frame resized-height)
        (set-frame-width frame resized-width)
        (set-frame-position frame
                            (+ monitor-x
                               (if wide
                                   (+ (- monitor-width
                                         (round (* monitor-width resize-factor)))
                                      pos-adjustment)
                                 0))
                            monitor-y)))))

;; Re-run when a monitor is plugged in, removed, rotated or changes resolution
(add-hook 'display-monitors-changed-functions #'safi/resize-frame)

(when window-system
  (safi/resize-frame))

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
