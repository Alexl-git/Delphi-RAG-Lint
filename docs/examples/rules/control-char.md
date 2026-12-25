---
rule: control-char
no-proof: the example files are plain text, and the character is not
no-compile: the character is only written as [NUL] here
---

# control-char

A character that nobody can see came in with copy and paste. The compiler reports an error on a line that looks correct, or the text in the program has one character too many. It is written as [NUL] here.

## Wrong

```pascal
const
  Greeting = 'Hello[NUL] world';
```

## Right

```pascal
const
  Greeting = 'Hello world';
```
