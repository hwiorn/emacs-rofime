# emacs-rofime

**RoFIME** (*Ring of Favorite Input Methods*) for GNU Emacs 28.1+.

Manage per-major-mode rings of favorite Emacs input methods and switch effortlessly between ASCII (`nil`), Korean Hangul, Dvorak, or any Quail input method across buffers, `isearch`, minibuffer, and Evil states.

## Features

- Per-major-mode (and derived-mode) input method rings (`rofime-favorite-input-methods`)
- Clean `global-minor-mode` (`rofime-mode`) with zero top-level keymap mutation and no obsolete `defadvice`
- Instant toggle between top two methods (`C-\` / `S-SPC` → `rofime-toggle`), full ring rotation (`rofime-rotate`), and interactive selection (`C-|` → `rofime-select`)
- Optional `isearch`, minibuffer, and `evil` insert-state integration

## Installation

### Elpaca + `use-package`

```elisp
(use-package rofime
  :ensure (:host github :repo "hwiorn/emacs-rofime" :files ("rofime.el"))
  :custom
  (rofime-favorite-input-methods
   '(((vtermrs-mode vterm-mode eat-mode eshell-mode term-mode shell-mode)
      nil "korean-hangul")
     (t nil "korean-hangul")))
  :hook (elpaca-after-init . rofime-mode))
```

## Commands

| Command | Default Key | Description |
|---|---|---|
| `rofime-toggle` | `C-\`, `S-SPC` | Toggle between the top two input methods in the current buffer's ring |
| `rofime-select` | `C-\|` | Pick an input method from the current ring via `completing-read` |
| `rofime-rotate` | — | Rotate through all input methods in the current ring |
| `rofime-add` | — | Add an input method to the front of the current buffer's ring |
| `rofime-remove` | — | Remove an input method from the current buffer's ring |
| `rofime-status` | — | Show current buffer's active input method and ring |

## Author & Credits

- **Maintainer / Modernized by:** Tim Lee (`hwiorn@gmail.com`)
- **Original concept & implementation:** slomo ([KLDP #506530](https://kldp.org/comment/506530))

## License

GPL-3.0-or-later
