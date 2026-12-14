# Text Editors and IDEs

Engineers have argued about editors for roughly as long as there have
been engineers. The vi-versus-Emacs dispute is older than most of the
people still conducting it, and it has outlived the hardware it was
first fought on. Emacs users have long been told that theirs is a
fine operating system lacking only a decent text editor; vi users have
been told that their editor has two modes, one of which beeps. Neither
camp has conceded anything, and neither will.

The argument this page cares about is narrower and more useful: what
separates a text editor from an integrated development environment,
and why the answer matters for every tool that touches a repository.

## A question for the reader

Consider Microsoft Word.

Text editor, or IDE?

It edits text. It opens a blank page, accepts typing, and saves a
file. By the loosest definition, it is a text editor with an unusually
large toolbar.

It is an IDE. Not because it is large (size is an accusation, not a
definition) but because of what it does around the text:

- **It is concerned with more than the text.** Fonts, margins,
  pagination, styles, embedded images, tracked changes, comments,
  tables of contents, mail merge. The words are one input among many
  to an artifact that is mostly not words.
- **It is scriptable.** Word has carried a full programming language
  for decades. Macros automate it, extend it, and, for a memorable
  stretch of the 1990s, spread viruses through it. An environment you
  can program is an environment, not an editor.
- **It integrates tools around the content.** Spelling and grammar
  checking, reference management, review workflows, version history,
  collaboration. Each is a separate tool, presented as one product.
- **What it saves is not what was typed.** A `.docx` file is a zip
  archive of XML parts. The text is in there somewhere, surrounded by
  everything else the application needed to remember.

That last point is the one that matters, and it can be tested. Suppose
an engineer opens a pull request whose only change is
`payment_service.docx`. The diff is a binary blob. `git blame` has
nothing to say. `grep` finds nothing. The linter refuses to run. The
reviewer's response is not a code review comment; it is a calendar
invitation titled "quick chat."

That engineer is going in timeout, and everyone understands why
without needing it explained. Code is plain text. The entire
toolchain around it assumes it: version control, diff, review,
search, linting, formatting, every editor ever written.

## The actual distinction

A **text editor** treats a file as a sequence of characters. It opens
the characters, changes them, and writes them back. Its understanding
of the file ends at lines and, in a good editor, syntax coloring.
`nano`, `vi`, TextMate, and Notepad live here.

An **integrated development environment** understands the file as part
of a program. It knows that `User` on line 12 is a class defined in
another file, that the test on line 40 can be run, that the method
being renamed is called from 30 places. It integrates the tools that
act on that understanding (build, run, test, debug, refactor,
inspect) behind one interface. JetBrains IDEs are built this way from
the start.

The line between them is a spectrum, not a wall:

- **vim and Emacs** start as editors and become environments through
  configuration. A sufficiently configured Emacs has a debugger, a
  mail client, and opinions. A sufficiently configured vim has a
  language server client and a plugin manager the framework declines
  to install.
- **VS Code** is an editor by construction and an IDE by extension.
  The core edits text; installed extensions supply the understanding.
  The [next page](choosing-an-ide.md) covers why that design matters.
- **JetBrains IDEs** are environments by construction. The editor is
  one panel of many.

## Where the framework draws its line

The framework does not care how much an editor understands. It cares
where that understanding is stored.

Word stores its understanding in the same file as the content. That
is the defining mistake, and it is why the `.docx` pull request is
absurd. A development tool may know as much about the code as it
likes, provided what it writes back to the source file is plain text
that every other tool can read.

Both IDE families the framework supports honor this. VS Code keeps
its project-level concerns in `.vscode/`; JetBrains keeps them in
`.idea/`. The source files stay text. A file saved by RubyMine opens
cleanly in vim, diffs cleanly in git, and passes through lefthook
unchanged. The committed project configuration is itself plain text,
JSON and XML, reviewed like any other change.

The same principle explains several framework positions that can
otherwise look fussy:

- **[Format on save is disabled](../../tools/editors.md#disable-format-on-save).**
  An editor that rewrites a file every time it is saved has decided
  the file's content on the engineer's behalf. Formatting belongs to an
  explicit command or a pre-commit hook, where it produces a reviewable
  diff.
- **[EditorConfig is committed](../../tools/code-quality.md#editor-normalization-editorconfig).**
  Indentation, line endings, and final newlines are properties of the
  text, so they are declared next to the text, where every editor reads
  them, not in any one editor's settings.
- **Every engineer keeps a terminal editor.** The framework sets vim as
  [`$EDITOR`](../../tools/editors.md#vim-the-universal-editor) because a
  commit message, a rebase todo list, and a config file on a remote host
  are all plain text, and none of them deserves an IDE's startup time.

## So which is needed?

Both. A terminal editor for the many small edits that happen outside a
project: commit messages, a config file over SSH, a quick look at a
log. An IDE for the sustained work inside one.

The rest of this series is about the IDE. The
[next page](choosing-an-ide.md) helps choose between the two families
the framework supports. Microsoft Word is not one of them.
