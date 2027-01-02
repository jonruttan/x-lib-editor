# editor/undo
# @weight 1

An Undo keeps a Buffer's changes as busybox vi's undo does: a stack of
records, chained or not, and a queue that makes a run of single bytes one
record.  Each case pushes a change, makes it on the buffer, and pops; a pop
answers each record it undid as (TYPE START LENGTH COUNT).

## one change

### a deletion put back

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "abc")
    (u push-delete! 1 1 (Undo alone))
    (b delete! 1 1)
    (def done (u pop!))
    (list done (Str8 sub 0 (b end) (b text)) (u modified))))
```
---
    (((1 1 1 1)) "abc" 0)

### an insertion taken out

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 2 (Undo alone))
    (b insert! 0 "ab")
    (list (u pop!) (b end))))
```
---
    (((0 0 2 1)) 0)

### nothing to undo

```x
(let ((b (Buffer make))) (null? ((Undo make b) pop!)))
```
---
    #t

### a change that may not be undone is not kept

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 2 (Undo none))
    (b insert! 0 "ab")
    (list (u stack) (u modified))))
```
---
    (() 0)

## chains

### one pop takes back a change and the one chained under it

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "x")
    (u push-insert! 1 1 (Undo chain))
    (b insert! 1 "y")
    (list (u pop!) (b end) (u modified))))
```
---
    (((2 1 1 2) (0 0 1 1)) 0 0)

### a chain that runs off the stack answers a chained record last

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo chain))
    (b insert! 0 "x")
    (def done (u pop!))
    (list done (Undo chained? (first (List last done))))))
```
---
    (((2 0 1 1)) #t)

## the queue

### a run of typing comes back as one

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo queued))
    (b insert! 0 "a")
    (u push-insert! 1 1 (Undo queued))
    (b insert! 1 "b")
    (u push-insert! 2 1 (Undo queued))
    (b insert! 2 "c")
    (list (u stack) (u pop!) (b end))))
```
---
    (() ((0 0 3 1)) 0)

### a run of backspacing comes back as one

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "abcde\n")
    (u push-delete! 2 1 (Undo queued))
    (b delete! 2 2)
    (u push-delete! 1 1 (Undo queued))
    (b delete! 1 1)
    (def done (u pop!))
    (list done (Str8 sub 0 (b end) (b text)))))
```
---
    (((1 1 2 1)) "abcde\n")

### a queued deletion as long as the text left keeps one byte fewer

busybox measures the queue against the text as it is when the queue is
committed, not as it was.

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "abc\n")
    (u push-delete! 2 1 (Undo queued))
    (b delete! 2 2)
    (u push-delete! 1 1 (Undo queued))
    (b delete! 1 1)
    (def done (u pop!))
    (list done (Str8 sub 0 (b end) (b text)))))
```
---
    (((1 1 1 1)) "ab\n")

### typing after backspacing commits the deletions first

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "ab\n")
    (u push-delete! 1 1 (Undo queued))
    (b delete! 1 1)
    (u push-insert! 1 1 (Undo queued))
    (b insert! 1 "x")
    (u commit!)
    (List map (fn (_ r) (first r)) (u stack))))
```
---
    (0 1)

## the count

### each record pushed counts, and a written text starts again at 0

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (u push-insert! 1 1 (Undo alone))
    (def n (u modified))
    (u modified! 0)
    (list n (u modified))))
```
---
    (2 0)

### a deletion of the whole text keeps one byte fewer

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "ab")
    (u push-delete! 0 2 (Undo alone))
    (first (rest (rest (first (u stack)))))))
```
---
    1

### flushing forgets the records

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (u flush!)
    (list (u stack) (u pop!))))
```
---
    (() ())

## making again

### an insertion undone is put back where it was

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "ad\n")
    (u push-insert! 1 2 (Undo alone))
    (b insert! 1 "bc")
    (u pop!)
    (def undone (Str8 sub 0 (b end) (b text)))
    (def again (u redo!))
    (list undone again (Str8 sub 0 (b end) (b text)) (u modified))))
```
---
    ("ad\n" ((0 1 2 1)) "abcd\n" 1)

### a deletion undone is made again, and can be undone again

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (b insert! 0 "abc")
    (u push-delete! 1 1 (Undo alone))
    (b delete! 1 1)
    (u pop!)
    (def again (u redo!))
    (def text (Str8 sub 0 (b end) (b text)))
    (u pop!)
    (list again text (Str8 sub 0 (b end) (b text)) (u modified))))
```
---
    (((1 1 1 1)) "ac" "abc" 0)

### a chain comes back whole, in the order it was made

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "x")
    (u push-insert! 1 1 (Undo chain))
    (b insert! 1 "y")
    (u pop!)
    (def again (u redo!))
    (def text (Str8 sub 0 (b end) (b text)))
    (list again text (u pop!) (b end))))
```
---
    (((0 0 1 1) (2 1 1 2)) "xy" ((2 1 1 2) (0 0 1 1)) 0)

### a run of typing comes back as one

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo queued))
    (b insert! 0 "a")
    (u push-insert! 1 1 (Undo queued))
    (b insert! 1 "b")
    (u pop!)
    (list (u redo!) (Str8 sub 0 (b end) (b text)))))
```
---
    (((0 0 2 1)) "ab")

### the last one undone is made again first

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "a")
    (u push-insert! 1 1 (Undo alone))
    (b insert! 1 "b")
    (u pop!)
    (u pop!)
    (u redo!)
    (def one (Str8 sub 0 (b end) (b text)))
    (u redo!)
    (list one (Str8 sub 0 (b end) (b text)) (u redo!))))
```
---
    ("a" "ab" ())

### a change after an undo leaves nothing to make again

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "a")
    (u pop!)
    (u push-insert! 0 1 (Undo queued))
    (b insert! 0 "z")
    (list (u redo!) (Str8 sub 0 (b end) (b text)))))
```
---
    (() "z")

### the count moves by as much as the undo took, from a written text too

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "a")
    (u pop!)
    (u modified! 0)
    (u redo!)
    (u modified)))
```
---
    1

### flushing, or forgetting, leaves nothing to make again

```x
(let ((b (Buffer make)))
  (let ((u (Undo make b)))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "a")
    (u pop!)
    (u flush!)
    (def flushed (u redo!))
    (u push-insert! 0 1 (Undo alone))
    (b insert! 0 "a")
    (u pop!)
    (u forget-undone!)
    (list flushed (u redo!))))
```
---
    (() ())
