// Copyright 2026 BitWise Media Group Ltd
// SPDX-License-Identifier: MIT
//
// The house markdown rules (.mise/.eslint-prose.config.mjs), plus the raw HTML
// the docs site uses on purpose: zensical `markdown` layout blocks (grid cards,
// split panes, steps), the interactive mockups and their figure captions, and
// inline path/label spans styled by docs/stylesheets. Everything else in the
// house config, ignores included, is reused as-is rather than copied, so it
// keeps tracking the library.
import house from "./.mise/.eslint-prose.config.mjs";

export default [
  ...house,
  {
    files: ["**/*.md"],
    rules: {
      "markdown/no-html": ["error", { allowed: ["div", "figcaption", "figure", "span"] }],
    },
  },
];
