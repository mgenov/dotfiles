;;; my-notes.el --- Markdown vault shortcuts -*- lexical-binding: t; -*-

(defvar my/notes-root (expand-file-name "~/work/notes/"))

(defun my/notes-buffer (path &optional template date title)
  "Visit PATH without displaying it, filling TEMPLATE only for new notes."
  (let* ((file (expand-file-name path my/notes-root))
         (new (not (file-exists-p file)))
         (buffer (find-file-noselect file)))
    (with-current-buffer buffer
      (when (and template new (zerop (buffer-size)) (not (buffer-modified-p)))
        (insert-file-contents (expand-file-name template my/notes-root))
        (dolist (pair (list (cons "{{date}}" date) (cons "{{title}}" title)))
          (goto-char (point-min))
          (while (search-forward (car pair) nil t)
            (replace-match (cdr pair) t t)))
        (goto-char (point-max)))
      (when (and (not new) (not (buffer-modified-p))
                 (not (verify-visited-file-modtime buffer)))
        (revert-buffer t t t)))
    buffer))

(defun my/notes-open (path &optional template date title)
  "Show PATH alongside the current buffer."
  (let ((buffer (my/notes-buffer path template date title)))
    (select-window
     (or (get-buffer-window buffer)
         (display-buffer-in-side-window buffer '((side . right) (window-width . 0.45)))))))

(defun my/notes-home ()
  (interactive)
  (my/notes-open "home.md"))

(defun my/notes-find ()
  "Pick a Markdown file by name from any project."
  (interactive)
  (let ((default-directory my/notes-root))
    (my/notes-open (completing-read "Note: " (process-lines "rg" "--files" "-g" "*.md")
                                    nil t))))

(defun my/notes-search ()
  "Search the Markdown vault with live previews."
  (interactive)
  (let ((consult-ripgrep-args (concat consult-ripgrep-args " --glob=*.md")))
    (consult-ripgrep my/notes-root)))

(defun my/notes-name (text)
  (let ((name (string-trim text)))
    (when (or (string-empty-p name) (string-match-p "[/\n\r]" name))
      (user-error "Enter a title without slashes or line breaks"))
    name))

(defun my/notes-daily (&optional suffix)
  "Open today's note.  With a prefix, prompt for a separate note title."
  (interactive (list (when current-prefix-arg (read-string "Daily title: "))))
  (let* ((date (format-time-string "%F"))
         (title (if suffix (my/notes-name suffix) date))
         (path (concat "daily/" date (when suffix (concat "-" title)) ".md"))
         (buffer (find-buffer-visiting (expand-file-name path my/notes-root)))
         (scan (expand-file-name "~/bin/claude-session-log")))
    ;; The scan can create today's file.  Run it before loading the template.
    (when (and (not suffix) (file-executable-p scan)
               (not (and buffer (buffer-modified-p buffer))))
      (let ((default-directory my/notes-root))
        (call-process scan nil nil nil "--scan")))
    (my/notes-open path "templates/daily.md" date title)))

(defun my/notes-capture (text)
  "Append a timestamped project note without leaving the current window."
  (interactive "sCapture: ")
  (my/notes-append "## Notes" "- " text))

(defun my/notes-task (text)
  "Add an unchecked task to today's diary."
  (interactive "sTask: ")
  (my/notes-append "## Tasks" "- [ ] " text))

(defun my/notes-append (section prefix text)
  (setq text (string-trim text))
  (when (or (string-empty-p text) (string-match-p "[\r\n]" text))
    (user-error "Enter one line of text"))
  (let* ((now (current-time))
         (date (format-time-string "%F" now))
         (path (concat "daily/" date ".md"))
         (existing (find-buffer-visiting (expand-file-name path my/notes-root)))
         (pending (and existing (buffer-modified-p existing)))
         (project (project-current))
         (entry (concat prefix (format-time-string "%H:%M" now)
                        (when project (format " [%s]" (project-name project)))
                        " " text)))
    (with-current-buffer (my/notes-buffer path "templates/daily.md" date date)
      (save-excursion
        (save-restriction
          (widen)
          (goto-char (point-min))
          (unless (re-search-forward (concat "^" (regexp-quote section) "[ \t]*$") nil t)
            (goto-char (point-max))
            (unless (bolp) (insert "\n"))
            (insert "\n" section))
          (let ((heading (point)))
            (if (re-search-forward "^##?[ \t]+" nil t)
                (beginning-of-line)
              (goto-char (point-max)))
            (skip-chars-backward " \t\r\n" heading)
            (end-of-line)
            ;; Reuse the blank checkbox in templates/daily.md.
            (if (and (equal section "## Tasks")
                     (save-excursion (beginning-of-line) (looking-at "- \\[ \\][ \t]*$")))
                (delete-region (line-beginning-position) (point))
              (when (= (point) heading) (insert "\n"))
              (insert "\n"))
            (insert entry)
            (when (eobp) (insert "\n")))))
      ;; Leave unrelated edits under the user's control.
      (if pending
          (message "Added to %s with your unsaved edits" path)
        (save-buffer)
        (message "Saved to %s" path)))))

(defun my/notes-concept (name)
  (interactive "sConcept: ")
  (let ((slug (replace-regexp-in-string "[[:space:]]+" "-" (my/notes-name name))))
    (my/notes-open (concat "concepts/" slug ".md") "templates/concept.md"
                   (format-time-string "%F") (subst-char-in-string ?- ?\s slug))))

(defun my/notes-session-id ()
  (save-excursion
    (beginning-of-line)
    (when (re-search-forward "](claude:\\([[:alnum:]][[:alnum:]-]*\\))" (line-end-position) t)
      (match-string-no-properties 1))))

(defun my/notes-session-live-p (id)
  (seq-some
   (lambda (path)
     (ignore-errors
       (with-temp-buffer
         (insert-file-contents path)
         (let ((session (json-parse-buffer :object-type 'alist)))
           (and (equal id (alist-get 'sessionId session))
                (process-attributes (alist-get 'pid session)))))))
   (file-expand-wildcards "~/.claude/sessions/*.json")))

(defun my/notes-open-session (id cwd)
  (let ((session (getenv "REX_SESSION"))
        (rex (if-let* ((dir (getenv "REX_BIN_DIR"))) (expand-file-name "rex" dir) "rex"))
        (project (replace-regexp-in-string "[. ]" "_" (file-name-nondirectory
                                                        (directory-file-name cwd)))))
    (cond
     ((my/notes-session-live-p id)
      ;; Resuming a live conversation would fork it.
      (if (and session (zerop (call-process rex nil nil nil "focus" "-s" project "agent")))
          (message "Switched to %s" project)
        (message "Session already running in %s" cwd)))
     (session
      (unless (zerop (call-process rex nil nil nil "window" "new" "-s" session
                                   "resumed" "-c" cwd "--" "claude" "--resume" id))
        (user-error "Could not open a Rex tab")))
     (t
      (kill-new (format "cd %s && claude --resume %s" (shell-quote-argument cwd) id))
      (message "Resume command copied for Rex (%s)" cwd)))))

(defun my/notes-resume ()
  "Resume the Claude session in Rex, or copy its command outside Rex."
  (interactive)
  (let* ((id (or (my/notes-session-id) (user-error "No Claude link on this line")))
         (file (car (file-expand-wildcards
                     (expand-file-name (concat "~/.claude/projects/*/" id ".jsonl"))))))
    (unless file (user-error "Claude transcript not found"))
    (with-temp-buffer
      (insert-file-contents file)
      (unless (re-search-forward "\"cwd\":[ \t]*\\(\"\\(?:[^\"\\\\]\\|\\\\.\\)*\"\\)" nil t)
        (user-error "No working directory in transcript"))
      (my/notes-open-session id (json-parse-string (match-string 1))))))

(defun my/notes-visit ()
  (when (and buffer-file-name (file-in-directory-p buffer-file-name my/notes-root))
    ;; Claude hooks can update the Sessions section while the file is open.
    (auto-revert-mode 1)
    (let ((normal-return (key-binding (kbd "RET"))))
      (use-local-map (copy-keymap (current-local-map)))
      (keymap-local-set "RET"
                        (lambda () (interactive)
                          (if (my/notes-session-id)
                              (my/notes-resume)
                            (call-interactively normal-return)))))))

(add-hook 'markdown-mode-hook #'my/notes-visit)
(keymap-global-set "C-c n h" #'my/notes-home)
(keymap-global-set "C-c n f" #'my/notes-find)
(keymap-global-set "C-c n g" #'my/notes-search)
(keymap-global-set "C-c n d" #'my/notes-daily)
(keymap-global-set "C-c n q" #'my/notes-capture)
(keymap-global-set "C-c n t" #'my/notes-task)
(keymap-global-set "C-c n c" #'my/notes-concept)
(keymap-global-set "C-c n r" #'my/notes-resume)

(provide 'my-notes)
