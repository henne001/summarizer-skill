# summarizer-skill

A [Claude Code](https://claude.com/claude-code) skill that turns slides, documents and transcripts into one PDF that explains the topic from scratch.

The summary is written for someone who is new to the topic. It gives the reason behind each concept, everyday examples, figures, worked results and common pitfalls. Dense material typically gives 8 to 14 pages.

## Install

You need Claude Code, LaTeX (`latexmk` and `pdflatex`) and poppler (`pdftotext` and `pdftoppm`). On Debian or Ubuntu:

```bash
sudo apt install latexmk texlive-latex-extra texlive-fonts-recommended texlive-pictures poppler-utils
```

Then copy the skill to your skills folder:

```bash
git clone https://github.com/henne001/summarizer-skill.git
mkdir -p ~/.claude/skills
cp -r summarizer-skill/skills/summarizer ~/.claude/skills/
```

## Use

Put the material in one folder, for example:

```
Solar panels/
  slides.pdf
  background.pdf
  talk - transcript.txt
```

Start `claude` in that folder and type:

```
/summarizer
```

Or point to a folder from anywhere: `/summarizer "/path/to/Solar panels"`. You can add wishes in plain words, such as "a 2-page overview" or "write it in Spanish".

You get two files in the same folder: `Solar panels - explained.pdf` and the LaTeX source it was built from, `Solar panels - explained.tex`.

- PDF, text and Markdown files are used. Slides or transcripts alone also work.
- Audio and video are not read. Make a transcript first.

## Good to know

- **Your files are sent to the AI model.** With Claude Code's default setup that is Anthropic, under the terms of your account. Check that you may share the material that way.
- **Summaries can contain errors,** and differ per model and per run. Check important facts against the sources.
- **Other tools:** [`SKILL.md`](skills/summarizer/SKILL.md) is plain text. Any AI agent that can read files and run commands can follow it.

## Licence

MIT
