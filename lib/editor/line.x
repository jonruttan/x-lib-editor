; # x-lib-editor -- what an editor is made of
;
; ## lib/editor/line.x -- a line typed: its editing, its search, its drawing
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A line typed in a field of one row, edited as x-lang's own lines are: the
; text and its cursor are x/repl/edit's Edit, moved by character, by word
; and to either end, killed and yanked, and Up and Down walk the lines of
; its kind typed before.  ctrl-r and ctrl-s search them back and forward as
; each key is typed; Enter takes the match, ctrl-g leaves the search, and
; any other key takes the match for editing.
;
; A key is x/repl/term's Term key: a symbol, or a string for text typed.
; Nothing here reads or writes the terminal: a line is drawn on an
; x/tui Screen row, its text in the styles its spans give, the cursor's
; cell in the cursor's style, and the column of the cursor answered.

(module editor/line)

(import x/repl/edit)
(import x/tui/screen)

(def %ln-min (fn (_ a b) (if (< a b) a b)))
(def %ln-max (fn (_ a b) (if (< a b) b a)))

; The search is (QUERY DIR HIT) or nil, HIT (INDEX . OFFSET) or nil.  The
; helpers take the method's field accessors: GET its field, PUT its
; set-field!.

(def %ln-hit
  (fn (_ get)
    (def s (get 'search))
    (if (null? s) () (List ref 2 s))))

; The search moved on, QUERY looked for walking DIR (back or forward)
; from the entry after the one found.
(def %ln-find!
  (fn (_ get put query dir)
    (def e (get 'edit))
    (def hit (%ln-hit get))
    (def from (match ((null? hit) (if (eq? dir (lit back)) 0 (- (List length (e hist)) 1)))
                     ((eq? dir (lit back)) (+ (first hit) 1))
                     (#t (- (first hit) 1))))
    (def found (if (str=? query "") () (e search query from dir)))
    (put 'search (list query dir (if (null? found) hit found)))))

; The match taken into the text, the search left.
(def %ln-take!
  (fn (_ get put)
    (def hit (%ln-hit get))
    (unless (null? hit) ((get 'edit) jump! (first hit) (rest hit)))
    (put 'search ())))

; A key typed into the search's query: the entry found kept while it
; still matches.
(def %ln-search-type!
  (fn (_ get put key)
    (def s (get 'search))
    (def query (Str8 append (first s) key))
    (def hit (List ref 2 s))
    (if (if (null? hit) #f (not (null? (Str8 index-of query (List ref (first hit) ((get 'edit) hist))))))
      (put 'search (list query (List ref 1 s) hit))
      (do (put 'search (list query (List ref 1 s) ()))
          (%ln-find! get put query (List ref 1 s))))))

; KEY to a search: answers what the line answers, or (lit again) for a key
; the search ended that the line is then to take.
(def %ln-search-key!
  (fn (_ get put key)
    (def s (get 'search))
    (def query (first s))
    (match
      ((eq? key (lit search-back)) (do (%ln-find! get put query (lit back)) ()))
      ((if (eq? key (lit search-forward)) #t (eq? key (lit ctrl-s))) (do (%ln-find! get put query (lit forward)) ()))
      ((eq? key (lit abort)) (do (put 'search ()) ()))
      ((eq? key (lit enter)) (do (%ln-take! get put) (lit enter)))
      ((eq? key (lit backspace))
        (do (put 'search (list "" (List ref 1 s) ()))
            (%ln-find! get put (if (str=? query "") "" (Str8 sub 0 (- (Str8 length query) 1) query)) (List ref 1 s))
            ()))
      ((str? key) (do (%ln-search-type! get put key) ()))
      (#t (do (%ln-take! get put) (lit again))))))

; KEY to the text: (lit enter), (lit cancel) or nil.
(def %ln-edit-key!
  (fn (_ get put key)
    (def e (get 'edit))
    (match
      ((eq? key (lit enter)) (lit enter))
      ((List includes? key (list (lit escape) (lit interrupt) (lit abort))) (lit cancel))
      ((eq? key (lit backspace)) (if (e empty?) (lit cancel) (do (e del-back!) ())))
      ((eq? key (lit delete)) (do (e del!) ()))
      ((eq? key (lit left)) (do (e back!) ()))
      ((eq? key (lit right)) (do (e forward!) ()))
      ((eq? key (lit home)) (do (e bol!) ()))
      ((eq? key (lit end)) (do (e eol!) ()))
      ((List includes? key (list (lit word-left) (lit ctrl-left) (lit alt-b))) (do (e back-word!) ()))
      ((List includes? key (list (lit word-right) (lit ctrl-right) (lit alt-f))) (do (e forward-word!) ()))
      ((eq? key (lit kill-bol)) (do (e kill-bol!) ()))
      ((eq? key (lit kill-eol)) (do (e kill-eol!) ()))
      ((eq? key (lit kill-word)) (do (e kill-word-back!) ()))
      ((List includes? key (list (lit yank) (lit ctrl-y))) (do (e yank!) ()))
      ((eq? key (lit up)) (do (e earlier!) ()))
      ((eq? key (lit down)) (do (e later!) ()))
      ((eq? key (lit search-back)) (do (put 'search (list "" (lit back) ())) ()))
      ((if (eq? key (lit search-forward)) #t (eq? key (lit ctrl-s))) (do (put 'search (list "" (lit forward) ())) ()))
      ((str? key) (do (e insert! key) ()))
      (#t ()))))

(def %ln-key!
  (fn (self get put key)
    (if (null? (get 'search))
      (%ln-edit-key! get put key)
      ((fn (_ r) (if (eq? r (lit again)) (self get put key) r)) (%ln-search-key! get put key)))))

; The prompt shown: PROMPT, or a search's own.
(def %ln-head
  (fn (_ s prompt)
    (if (null? s) prompt
      (Str8 append "(" (if (eq? (List ref 1 s) (lit back)) "search back" "search forward") " `" (first s) "'"
        (if (if (null? (List ref 2 s)) (not (str=? (first s) "")) #f) " not found" "") "): "))))

; TEXT with the cursor at AT drawn on SCREEN at ROW from column COL, COLS
; wide, after HEAD; a line too long shows the part about the cursor, ...
; for what is before it.  Answers the cursor's column.
(def %ln-draw!
  (fn (_ screen row col cols head prompt-style text at spans cursor-style)
    (def n (Str8 length text))
    (def room (%ln-max 4 (- (- cols 1) (Str8 length head))))
    (def from (if (< at (- room 1)) 0 (- at (- room 4))))
    (def shown-n (if (= from 0) (%ln-min n room) (%ln-min (- n from) (- room 3))))
    (def left (+ col (+ (Str8 length head) (if (= from 0) 0 3))))
    (Screen put screen row col head prompt-style)
    (when (< 0 from) (Screen put screen row (+ col (Str8 length head)) "..." 0))
    (Screen put screen row left (Str8 sub from shown-n text) 0)
    (List for-each
      (fn (_ sp)
        (def o (%ln-max (first sp) from))
        (def e (%ln-min (+ (first sp) (List ref 1 sp)) (+ from shown-n)))
        (when (< o e) (Screen put screen row (+ left (- o from)) (Str8 sub o (- e o) text) (List ref 2 sp))))
      (if (null? spans) () (spans text)))
    (def at-col (+ left (- at from)))
    (Screen put screen row at-col (if (< at n) (Str8 sub at 1 text) " ") cursor-style)
    (%ln-min (+ col (- cols 1)) at-col)))

(def-class Line ()
  (doc "A line typed: edited as x-lang's lines are, its kind's earlier lines walked and searched, drawn on a Screen row."
    (note "A key is Term key's: a symbol, or a string for text typed. key! answers 'enter, 'cancel or nil.")
    (example "(let ((l (Line make 'cmd \"ab\" ()))) (l key! 'left) (l key! \"X\") (list (l text) (l point)))" "(\"aXb\" 2)")
    (see key!) (see draw!) (see remember!))

  edit    ; the text and its cursor, an Edit
  kind    ; the kind of line, which history it walks
  search  ; (QUERY DIR HIT) while searching, or nil

  (static
    (method make (self (param kind ANY "The kind of line")
                       (param text STRING "The text to start with, the cursor at its end")
                       (param hist LIST "The lines of the kind typed before, newest first"))
      (doc "A line of KIND holding TEXT, walking HIST."
        (returns Line "New line")
        (example "((Line make 'cmd \"ab\" ()) point)" "2"))
      (def e (Edit make hist))
      (e set-text! text)
      (new-from self (list 'edit e 'kind kind 'search ()))))

  (method kind (self)
    (doc "The kind of line." (returns ANY "Its kind"))
    (field 'kind))

  (method line (self)
    (doc "The text being edited, a search's match aside."
      (returns STRING "The text")
      (example "((Line make 'cmd \"ab\" ()) line)" "\"ab\""))
    ((field 'edit) text))

  (method text (self)
    (doc "The text shown: a search's match while one is found, else the text being edited."
      (returns STRING "The text")
      (example "(let ((l (Line make 'cmd \"\" (list \"ls b\" \"cd\")))) (l key! 'search-back) (l key! \"c\") (l text))" "\"cd\""))
    (def hit (%ln-hit field))
    (if (null? hit) ((field 'edit) text) (List ref (first hit) ((field 'edit) hist))))

  (method point (self)
    (doc "The cursor shown, a byte offset in text."
      (returns INTEGER "The offset")
      (example "((Line make 'cmd \"abc\" ()) point)" "3"))
    (def hit (%ln-hit field))
    (if (null? hit) ((field 'edit) point) (rest hit)))

  (method searching? (self)
    (doc "Whether a search is under way." (returns BOOL "True while searching"))
    (not (null? (field 'search))))

  (method history (self)
    (doc "The lines of the kind, newest first, the one entered included once remember! has taken it."
      (returns LIST "Lines"))
    ((field 'edit) hist))

  (method remember! (self)
    (doc "The text the newest line of the history walked."
      (returns Line "self")
      (example "(let ((l (Line make 'cmd \"ls\" ()))) (l remember!) (l history))" "(\"ls\")"))
    ((field 'edit) remember! ((field 'edit) text))
    self)

  (method key! (self (param key ANY "A key: a symbol, or a string for text typed"))
    (doc "KEY taken: answers 'enter when the line is entered, 'cancel when it is left, else nil. Backspace on an empty line leaves it, as Escape does."
      (returns ANY "'enter, 'cancel or nil")
      (example "((Line make 'cmd \"\" ()) key! 'backspace)" "'cancel"))
    (%ln-key! field set-field! key))

  (method draw! (self (param screen VECTOR "A Screen")
                      (param row INTEGER "Its row")
                      (param col INTEGER "The first column")
                      (param cols INTEGER "The columns it takes")
                      (param prompt STRING "The prompt before the text")
                      (param prompt-style INTEGER "The prompt's style")
                      (param spans ANY "(fn (_ text) ((OFFSET LENGTH STYLE) ...)) for the text's styles, or nil")
                      (param cursor-style INTEGER "The style of the cell at the cursor"))
    (doc "The line drawn on SCREEN at ROW from COL, COLS wide: PROMPT in PROMPT-STYLE (a search's own prompt in its place), the text in the styles SPANS gives, the cell at the cursor in CURSOR-STYLE. A line too long shows the part about the cursor, ... for what is before it."
      (returns INTEGER "The cursor's column"))
    (def text (self text))
    (%ln-draw! screen row col cols (%ln-head (field 'search) prompt) prompt-style
               text (%ln-min (self point) (Str8 length text)) spans cursor-style)))

; Line is the module's own, taken with (import editor/line Line): x-lang's
; x/repl/line has a class of the name in the root.
(provide editor/line (own Line))
