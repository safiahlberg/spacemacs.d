;; ---------------------------------------
;; Markdown configuration
;; ---------------------------------------

;; ---------------------------------------
;; Live preview in an external browser
;;
;; The markdown layer's own live preview (`SPC m c P') renders into an eww
;; buffer inside Emacs.  This serves the *live buffer* over HTTP instead, so a
;; real browser can show it, refreshed over a websocket on every keystroke.
;;
;; Both packages ship with the markdown layer - nothing extra to install - but
;; the conversion itself is done by `markdown-command', which markdown-mode
;; picks from the first of markdown/pandoc/markdown_py/cmark/cmark-gfm found on
;; PATH.  Install one (`pacman -S pandoc-cli') or the preview is empty.

(defun safi/markdown-imp-filter (buffer)
  "Render BUFFER's markdown as a standalone HTML page for impatient-mode."
  (princ
   (with-temp-buffer
     (let ((tmp (buffer-name)))
       (set-buffer buffer)
       (set-buffer (markdown tmp))
       (format "<!DOCTYPE html><html><head><meta charset=\"utf-8\">
<style>body{max-width:46em;margin:2em auto;padding:0 1em;line-height:1.6;
 font-family:system-ui,sans-serif}
pre{background:#f6f8fa;padding:1em;border-radius:6px;overflow:auto}
code{background:#f6f8fa;border-radius:4px;padding:.1em .3em}
table{border-collapse:collapse}td,th{border:1px solid #d0d7de;padding:.4em .8em}
@media(prefers-color-scheme:dark){body{background:#0d1117;color:#e6edf3}
 pre,code{background:#161b22}td,th{border-color:#30363d}}</style></head>
<body>%s</body></html>" (buffer-string))))
   (current-buffer)))

(defun safi/markdown-preview-in-browser ()
  "Serve the current markdown buffer live and open it in the browser.
Served from `httpd-port' (8080 by default) at /imp/, and re-rendered as
the buffer is edited."
  (interactive)
  (require 'impatient-mode)
  (unless (httpd-running-p) (httpd-start))
  (impatient-mode 1)
  (imp-set-user-filter #'safi/markdown-imp-filter)
  (imp-visit-buffer))

;; The layer binds every markdown key in each mode of
;; `markdown--key-bindings-modes' separately, because `SPC m' is a bind-map
;; whose :major-modes list is matched with `memq' against `major-mode' - a
;; derived mode does not inherit the parent's leader map.  Bind over the same
;; list so `SPC m c b' exists in gfm-mode too, not just markdown-mode.
(with-eval-after-load 'markdown-mode
  (dolist (mode markdown--key-bindings-modes)
    (spacemacs/set-leader-keys-for-major-mode mode
      "cb" 'safi/markdown-preview-in-browser)))
;; ---------------------------------------
