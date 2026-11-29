# editor/line
# @weight 1

A Line is a line typed, taking Term key's keys: a symbol, or a string for
text typed.  `line-keys!` hands it a list of keys and answers what the last
one answered.

## editing

### the cursor moves by a character, a word and to either end, and text goes in at it

```x
(let ((l (Line make 'cmd "" ())))
  (line-keys! l (list "set bpm 120" 'left 'left 'left "x"))
  (def a (list (l text) (l point)))
  (line-keys! l (list 'alt-b 'alt-b "y" 'home "z" 'end))
  (list a (l text) (l point)))
```
---
    (("set bpm x120" 9) "zset ybpm x120" 14)

### kills and the yank

```x
(let ((l (Line make 'cmd "one two three" ())))
  (line-keys! l (list 'kill-word))
  (def a (l text))
  (line-keys! l (list 'home 'yank))
  (def b (l text))
  (line-keys! l (list 'kill-eol))
  (list a b (l text)))
```
---
    ("one two " "threeone two " "three")

### Enter enters, Escape cancels, Backspace on an empty line cancels

```x
(list (line-keys! (Line make 'cmd "ab" ()) (list 'enter))
      (line-keys! (Line make 'cmd "ab" ()) (list 'escape))
      (line-keys! (Line make 'cmd "ab" ()) (list 'backspace))
      (line-keys! (Line make 'cmd "ab" ()) (list 'backspace 'backspace 'backspace)))
```
---
    ('enter 'cancel () 'cancel)

## the history

### Up and Down walk the lines before, the line being typed kept

```x
(let ((l (Line make 'cmd "" (list "new" "old"))))
  (line-keys! l (list "draft" 'up))
  (def a (l text))
  (line-keys! l (list 'up))
  (def b (l text))
  (line-keys! l (list 'down 'down))
  (list a b (l text)))
```
---
    ("new" "old" "draft")

### remember! makes the line the newest

```x
(let ((l (Line make 'cmd "ls" (list "cd"))))
  (l remember!)
  (l history))
```
---
    ("ls" "cd")

### ctrl-r searches back as it is typed, again the one before; Enter takes the match

```x
(let ((l (Line make 'cmd "" (list "ls b" "cd" "ls a"))))
  (line-keys! l (list 'search-back "ls"))
  (def a (list (l text) (l point) (l searching?)))
  (line-keys! l (list 'search-back))
  (def b (l text))
  (def r (line-keys! l (list 'enter)))
  (list a b r (l line) (l searching?)))
```
---
    (("ls b" 0 #t) "ls a" 'enter "ls a" #f)

### ctrl-g leaves the search, the line as it was; another key takes the match

```x
(let ((l (Line make 'cmd "x" (list "cd"))))
  (line-keys! l (list 'search-back "c" 'abort))
  (def a (l text))
  (line-keys! l (list 'search-back "c" 'end "!"))
  (list a (l text) (l searching?)))
```
---
    ("x" "cd!" #f)

## drawing

### the prompt in its style, the cell at the cursor in the cursor's, at the column given

```x
(let ((s (Screen make 2 20)) (l (Line make 'cmd "bpm 120" ())))
  (line-keys! l (list 'left 'left))
  (def col (l draw! s 1 2 18 ":" 7 () 9))
  (list (Str8 trim-right (Screen row-text s 1)) col (Screen style-at s 1 2) (Screen style-at s 1 8)))
```
---
    ("  :bpm 120" 8 7 9)

### a long line shows the part about the cursor

```x
(let ((s (Screen make 1 30)) (l (Line make 'cmd "bpm 120abcdefghijklmnopqrstuvwxyz0123456789" ())))
  (l draw! s 0 0 30 ":" 0 () 0)
  (def a (Str8 trim-right (Screen row-text s 0)))
  (l key! 'home)
  (l draw! s 0 0 30 ":" 0 () 0)
  (list a (Str8 trim-right (Screen row-text s 0))))
```
---
    (":...mnopqrstuvwxyz0123456789" ":bpm 120abcdefghijklmnopqrstu")

### a search's own prompt

```x
(let ((s (Screen make 1 40)) (l (Line make 'cmd "" (list "cd"))))
  (line-keys! l (list 'search-back "q"))
  (l draw! s 0 0 40 ":" 0 () 0)
  (Str8 trim-right (Screen row-text s 0)))
```
---
    "(search back `q' not found):"
