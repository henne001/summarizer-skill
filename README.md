# summarizer-skill

A [Claude Code](https://claude.com/claude-code) skill that turns slides, documents and transcripts into one PDF that explains the topic from scratch.

The summary is written for someone who is new to the topic. It uses simple English and follows one storyline: each topic starts with the problem it solves, and each step in a method or example comes with its reason. It also explains the symbols next to the text that uses them, and gives figures and a one-page recap. Dense material typically gives 12 to 18 pages.

## Start

You need [Docker](https://docs.docker.com/get-docker/) and a Claude subscription or an Anthropic API key. Everything else is in the container: Claude Code, LaTeX and the PDF tools.

```bash
git clone https://github.com/henne001/summarizer-skill.git
cd summarizer-skill
./summarize "/path/to/Solar panels"
```

The first run builds the image (a few minutes, about 2.5 GB) and asks you to log in once. You can give several folders at once.

Put the material of one topic in one folder, for example:

```
Solar panels/
  slides.pdf
  background.pdf
  talk - transcript.txt
```

You get two files in the same folder: `Solar panels - explained.pdf` and the LaTeX source it was built from, `Solar panels - explained.tex`.

- PDF, text and Markdown files are used, also in subfolders. Slides or transcripts alone also work.
- Audio and video are not read. Make a transcript first.

| Option | What it does |
| --- | --- |
| `--model NAME` | use another model, for example `opus` or `sonnet` |
| `--force` | replace a summary that is already there |
| `--login` | only log in |

To use an API key or another server instead of logging in, see [`.env.example`](.env.example).

## Use the skill without Docker

Install Claude Code, LaTeX and poppler yourself. On Debian or Ubuntu, the last two are:

```bash
sudo apt install latexmk texlive-latex-extra texlive-fonts-recommended texlive-pictures poppler-utils
```

Copy the skill to your skills folder:

```bash
mkdir -p ~/.claude/skills && cp -r skills/summarizer ~/.claude/skills/
```

Then start `claude` in the folder with your material and type `/summarizer`. You can add wishes in plain words, such as "a 2-page overview" or "write it in Spanish".

## Good to know

- **Your files are sent to the AI model.** With Claude Code's default setup that is Anthropic, under the terms of your account. Check that you may share the material that way.
- **Summaries can contain errors,** and differ per model and per run. Check important facts against the sources.
- **Other tools:** [`SKILL.md`](skills/summarizer/SKILL.md) is plain text. Any AI agent that can read files and run commands can follow it.

## Safety

- In the container, the model works on copies of your files. It cannot change your folder or see the rest of your computer. Only the finished PDF and `.tex` are copied back.
- It does have internet access, which it needs to reach the model, and it can read the login used in the container. So only use files you trust: a document could contain hidden instructions.
- The login is kept in the Docker volume `summarizer-login`. To remove it: `docker volume rm summarizer-login`.

## Development

`tests/run.sh` runs the whole container against a stand-in for the model. It needs Docker and Node, but no account. Developed and tested on Linux; Mac and Windows (inside WSL) should work, but have not been tested.

## Licence

MIT
