;;; rofime.el --- Ring of Favorite Input Methods for Emacs -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>

;; Author: Tim Lee <hwiorn@gmail.com>
;; Maintainer: Tim Lee <hwiorn@gmail.com>
;; URL: https://github.com/hwiorn/emacs-rofime
;; Version: 1.0.0
;; Package-Requires: ((emacs "28.1"))
;; Keywords: i18n, multilingual, input-method, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;; RoFIME (Ring of Favorite Input Methods) manages per-major-mode rings of
;; favorite Emacs input methods, allowing fast cycling/toggling between two or
;; more input methods (e.g., English/Dvorak, Korean Hangul, nil for terminals)
;; across buffers, isearch, minibuffer, and optional Evil states.
;;
;; Based on the original RoFIME concept by slomo (https://kldp.org/comment/506530),
;; modernized and extended by Tim Lee <hwiorn@gmail.com>.
;;
;; Enable globally with:
;;   (rofime-mode 1)

;;; Code:

(require 'cl-lib)

(defgroup rofime nil
  "Ring of Favorite Input Methods."
  :group 'leim
  :prefix "rofime-")

(defcustom rofime-favorite-input-methods
  '((t nil "korean-hangul"))
  "Alist mapping major modes (or lists of major modes) to input-method rings.
Each entry has the form (MODE-SPEC . METHODS), where MODE-SPEC is:
- a major-mode symbol (matched via `eq' or `derived-mode-p'),
- a list of major-mode symbols, or
- `t' as the default fallback entry.

METHODS is a list of input method names (strings) or nil (for no input method)."
  :type '(alist :key-type (choice (const :tag "Default" t)
                                  (symbol :tag "Major mode")
                                  (repeat :tag "Major modes" symbol))
                :value-type (repeat (choice (const :tag "None (ASCII)" nil)
                                            (string :tag "Input method"))))
  :group 'rofime)

(defcustom rofime-override-isearch t
  "When non-nil, bind `rofime-toggle' in `isearch-mode-map'."
  :type 'boolean
  :group 'rofime)

(defcustom rofime-override-minibuffer t
  "When non-nil, sync the minibuffer input method with the active ring."
  :type 'boolean
  :group 'rofime)

(defcustom rofime-evil-integration t
  "When non-nil, integrate `rofime-toggle' with Evil insert/replace states."
  :type 'boolean
  :group 'rofime)

(defvar-local rofime--ring nil
  "Buffer-local ring of favorite input methods for the current buffer.")

(defvar rofime--saved-isearch-bindings nil
  "Saved `isearch-mode-map' bindings restored when `rofime-mode' is disabled.")

;;; Ring selection and operations

(defun rofime--match-mode-spec (spec)
  "Return non-nil if current `major-mode' matches SPEC."
  (cond
   ((eq spec t) t)
   ((symbolp spec) (or (eq major-mode spec) (derived-mode-p spec)))
   ((listp spec) (cl-some #'rofime--match-mode-spec spec))
   (t nil)))

(defun rofime-select-favorite-input-method ()
  "Return a fresh copy of the favorite input-method ring for the current buffer."
  (let* ((exact (cl-find-if
                 (lambda (entry)
                   (let ((spec (car entry)))
                     (cond
                      ((eq spec t) nil)
                      ((symbolp spec) (eq major-mode spec))
                      ((listp spec) (memq major-mode spec))
                      (t nil))))
                 rofime-favorite-input-methods))
         (derived (or exact
                      (cl-find-if
                       (lambda (entry)
                         (and (not (eq (car entry) t))
                              (rofime--match-mode-spec (car entry))))
                       rofime-favorite-input-methods)))
         (fallback (or derived (assq t rofime-favorite-input-methods))))
    (copy-sequence (cdr fallback))))

(defun rofime--ensure-ring ()
  "Ensure buffer-local `rofime--ring' is initialized and return it."
  (unless rofime--ring
    (setq rofime--ring (rofime-select-favorite-input-method)))
  rofime--ring)

(defvar evil-state)
(defvar evil-input-method)

(defcustom rofime-auto-activate t
  "When non-nil, automatically prime each buffer with the head of its RoFIME ring."
  :type 'boolean
  :group 'rofime)

(defun rofime--evil-non-input-state-p ()
  "Return non-nil when Evil is active in a non-text-input state."
  (and (bound-and-true-p evil-local-mode)
       (memq (bound-and-true-p evil-state) '(normal motion visual operator))))

(defun rofime--apply-input-method (im)
  "Activate input method IM in the current buffer, or deactivate if nil.
When Evil is in a non-input state, update `evil-input-method' so the new
layout takes effect immediately upon entering Insert/Replace/Emacs state."
  (setq-local default-input-method im)
  (when (bound-and-true-p evil-local-mode)
    (setq-local evil-input-method im))
  (if (rofime--evil-non-input-state-p)
      (when current-input-method
        (deactivate-input-method))
    (if im
        (set-input-method im)
      (deactivate-input-method))))

(defun rofime-swap-heads (ring)
  "Swap the first two elements of RING and return the updated list.
If RING has fewer than two elements, return RING unchanged."
  (if (and (consp ring) (consp (cdr ring)))
      (cons (cadr ring) (cons (car ring) (cddr ring)))
    ring))

(defun rofime-rotate-list (ring)
  "Rotate RING left by one element and return the new list."
  (if (and (consp ring) (consp (cdr ring)))
      (append (cdr ring) (list (car ring)))
    ring))

;;; Interactive commands

;;;###autoload
(defun rofime-add (im)
  "Add input method IM to the front of the current buffer's RoFIME ring."
  (interactive
   (list (read-input-method-name "Add input method to RoFIME ring: ")))
  (let ((ring (rofime--ensure-ring)))
    (setq ring (cl-remove im ring :test #'equal))
    (setq rofime--ring (cons im ring))
    (rofime--apply-input-method im)
    (message "RoFIME: added %s (%S)" (or im "nil") rofime--ring)))

;;;###autoload
(defun rofime-remove (im)
  "Remove input method IM from the current buffer's RoFIME ring."
  (interactive
   (let* ((ring (rofime--ensure-ring))
          (choices (mapcar (lambda (x) (or x "nil")) ring))
          (picked (completing-read "Remove input method from RoFIME ring: " choices nil t)))
     (list (if (string= picked "nil") nil picked))))
  (let ((ring (cl-remove im (rofime--ensure-ring) :test #'equal)))
    (setq rofime--ring ring)
    (when ring
      (rofime--apply-input-method (car ring)))
    (message "RoFIME: removed %s (%S)" (or im "nil") rofime--ring)))

;;;###autoload
(defun rofime-toggle ()
  "Toggle between the first two input methods in the current buffer's RoFIME ring."
  (interactive)
  (let ((ring (rofime--ensure-ring)))
    (cond
     ((>= (length ring) 2)
      (setq rofime--ring (rofime-swap-heads ring))
      (rofime--apply-input-method (car rofime--ring)))
     ((= (length ring) 1)
      (if current-input-method
          (deactivate-input-method)
        (rofime--apply-input-method (car ring))))
     (t
      (call-interactively #'toggle-input-method)))))

;;;###autoload
(defun rofime-rotate ()
  "Rotate through all input methods in the current buffer's RoFIME ring."
  (interactive)
  (let ((ring (rofime--ensure-ring)))
    (when (>= (length ring) 2)
      (setq rofime--ring (rofime-rotate-list ring))
      (rofime--apply-input-method (car rofime--ring)))))

;;;###autoload
(defun rofime-select ()
  "Interactively select an input method from the current buffer's RoFIME ring."
  (interactive)
  (let* ((ring (rofime--ensure-ring))
         (choices (mapcar (lambda (x) (or x "nil")) ring))
         (picked (completing-read "RoFIME input method: " choices nil t))
         (im (if (string= picked "nil") nil picked)))
    (setq rofime--ring (cons im (cl-remove im ring :test #'equal)))
    (rofime--apply-input-method im)))

;;;###autoload
(defun rofime-status ()
  "Display the current buffer's active input method and RoFIME ring."
  (interactive)
  (message "RoFIME [%s]: active=%S ring=%S"
           major-mode current-input-method (rofime--ensure-ring)))

;;; Hooks and mode integration

(defun rofime--sync-buffer (&optional _frame-or-window)
  "Initialize buffer-local RoFIME ring and `default-input-method' if needed."
  (unless (minibufferp)
    (let* ((was-uninitialized (null rofime--ring))
           (ring (rofime--ensure-ring)))
      (when ring
        (setq-local default-input-method (car ring))
        (when (and was-uninitialized rofime-auto-activate (car ring))
          (rofime--apply-input-method (car ring)))))))

(defun rofime--on-major-mode-change ()
  "Reset buffer-local RoFIME ring when `major-mode' changes."
  (setq rofime--ring (rofime-select-favorite-input-method))
  (when rofime--ring
    (setq-local default-input-method (car rofime--ring))
    (when (and rofime-auto-activate (car rofime--ring))
      (rofime--apply-input-method (car rofime--ring)))))

(defun rofime--on-minibuffer-setup ()
  "Sync minibuffer input method with the previous buffer's RoFIME ring."
  (when rofime-override-minibuffer
    (let* ((src-buf (window-buffer (minibuffer-selected-window)))
           (im (when (buffer-live-p src-buf)
                 (with-current-buffer src-buf
                   (car (rofime--ensure-ring))))))
      (rofime--apply-input-method im))))

(defun rofime--install-isearch-bindings ()
  "Bind `rofime-toggle' in `isearch-mode-map'."
  (when (and rofime-override-isearch (boundp 'isearch-mode-map))
    (setq rofime--saved-isearch-bindings
          (list (cons (kbd "C-\\") (lookup-key isearch-mode-map (kbd "C-\\")))
                (cons (kbd "S-SPC") (lookup-key isearch-mode-map (kbd "S-SPC")))))
    (define-key isearch-mode-map (kbd "C-\\") #'rofime-toggle)
    (define-key isearch-mode-map (kbd "S-SPC") #'rofime-toggle)))

(defun rofime--restore-isearch-bindings ()
  "Restore original `isearch-mode-map' bindings."
  (when (and rofime--saved-isearch-bindings (boundp 'isearch-mode-map))
    (dolist (pair rofime--saved-isearch-bindings)
      (define-key isearch-mode-map (car pair) (cdr pair)))
    (setq rofime--saved-isearch-bindings nil)))

(defun rofime--setup-evil ()
  "Optionally integrate `rofime-toggle' with Evil states."
  (when (and rofime-evil-integration (featurep 'evil))
    (when (boundp 'evil-insert-state-map)
      (define-key evil-insert-state-map (kbd "C-\\") #'rofime-toggle)
      (define-key evil-insert-state-map (kbd "S-SPC") #'rofime-toggle))))

(defvar rofime-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "C-\\") #'rofime-toggle)
    (define-key map (kbd "S-SPC") #'rofime-toggle)
    (define-key map (kbd "C-|") #'rofime-select)
    map)
  "Keymap for `rofime-mode'.")

;;;###autoload
(define-minor-mode rofime-mode
  "Global minor mode for Ring of Favorite Input Methods (RoFIME)."
  :global t
  :group 'rofime
  :keymap rofime-mode-map
  (if rofime-mode
      (progn
        (add-hook 'after-change-major-mode-hook #'rofime--on-major-mode-change)
        (add-hook 'window-buffer-change-functions #'rofime--sync-buffer)
        (add-hook 'minibuffer-setup-hook #'rofime--on-minibuffer-setup)
        (rofime--install-isearch-bindings)
        (with-eval-after-load 'evil
          (rofime--setup-evil))
        (rofime--sync-buffer))
    (remove-hook 'after-change-major-mode-hook #'rofime--on-major-mode-change)
    (remove-hook 'window-buffer-change-functions #'rofime--sync-buffer)
    (remove-hook 'minibuffer-setup-hook #'rofime--on-minibuffer-setup)
    (rofime--restore-isearch-bindings)))

(provide 'rofime)

;;; rofime.el ends here
