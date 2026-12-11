;;; rofime-test.el --- ERT tests for emacs-rofime -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>
;; Author: Tim Lee <hwiorn@gmail.com>

(require 'ert)
(require 'rofime)

(ert-deftest rofime-test-swap-heads ()
  (should (equal (rofime-swap-heads '("a" "b" "c")) '("b" "a" "c")))
  (should (equal (rofime-swap-heads '(nil "korean-hangul")) '("korean-hangul" nil)))
  (should (equal (rofime-swap-heads '("only")) '("only")))
  (should (equal (rofime-swap-heads nil) nil)))

(ert-deftest rofime-test-rotate-list ()
  (should (equal (rofime-rotate-list '("a" "b" "c")) '("b" "c" "a")))
  (should (equal (rofime-rotate-list '("only")) '("only")))
  (should (equal (rofime-rotate-list nil) nil)))

(ert-deftest rofime-test-mode-selection-exact-and-derived ()
  (let ((rofime-favorite-input-methods
         '(((prog-mode) nil "korean-hangul")
           (emacs-lisp-mode "korean-hangul" nil)
           (t "english-dvorak" "korean-hangul"))))
    (with-temp-buffer
      (emacs-lisp-mode)
      (should (equal (rofime-select-favorite-input-method) '("korean-hangul" nil))))
    (with-temp-buffer
      (c-mode)
      (should (equal (rofime-select-favorite-input-method) '(nil "korean-hangul"))))
    (with-temp-buffer
      (fundamental-mode)
      (should (equal (rofime-select-favorite-input-method) '("english-dvorak" "korean-hangul"))))))

(ert-deftest rofime-test-add-deduplicates-strings-with-equal ()
  (let ((rofime-favorite-input-methods '((t nil "korean-hangul"))))
    (with-temp-buffer
      (rofime-add "korean-hangul")
      (should (equal rofime--ring '("korean-hangul" nil)))
      (rofime-add (copy-sequence "korean-hangul"))
      (should (equal rofime--ring '("korean-hangul" nil))))))

(ert-deftest rofime-test-toggle-swaps-and-activates ()
  (let ((rofime-favorite-input-methods '((t nil "korean-hangul"))))
    (with-temp-buffer
      (rofime--on-major-mode-change)
      (should (equal rofime--ring '(nil "korean-hangul")))
      (rofime-toggle)
      (should (equal rofime--ring '("korean-hangul" nil)))
      (should (equal current-input-method "korean-hangul"))
      (rofime-toggle)
      (should (equal rofime--ring '(nil "korean-hangul")))
      (should (null current-input-method)))))

(ert-deftest rofime-test-mode-enable-and-disable-cleans-hooks ()
  (unwind-protect
      (progn
        (rofime-mode 1)
        (should (memq #'rofime--on-major-mode-change after-change-major-mode-hook))
        (should (memq #'rofime--sync-buffer window-buffer-change-functions))
        (should (memq #'rofime--on-minibuffer-setup minibuffer-setup-hook))
        (rofime-mode -1)
        (should-not (memq #'rofime--on-major-mode-change after-change-major-mode-hook))
        (should-not (memq #'rofime--sync-buffer window-buffer-change-functions))
        (should-not (memq #'rofime--on-minibuffer-setup minibuffer-setup-hook)))
    (rofime-mode -1)))

(provide 'rofime-test)
;;; rofime-test.el ends here
