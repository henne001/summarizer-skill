# Claude Code plus everything the skill uses: LaTeX, PDF tools and Python.
FROM node:24-trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      latexmk texlive-latex-recommended texlive-latex-extra texlive-pictures texlive-science \
      texlive-fonts-recommended texlive-fonts-extra-links lmodern cm-super \
      poppler-utils python3 gosu ca-certificates ripgrep procps \
 && rm -rf /var/lib/apt/lists/*
RUN npm install -g @anthropic-ai/claude-code@2.1.357 && npm cache clean --force
# The agent runs as its own user. /host is closed to it, so it only sees copies of the source files.
RUN useradd --uid 10001 --create-home agent \
 && install -d -o agent -g agent /login /work \
 && install -d -m 700 /host
ENV CLAUDE_CONFIG_DIR=/login DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 LANG=C.UTF-8
VOLUME /login
COPY skills /opt/skills
COPY docker/entrypoint.sh docker/progress.mjs /opt/
WORKDIR /work
ENTRYPOINT ["bash", "/opt/entrypoint.sh"]
