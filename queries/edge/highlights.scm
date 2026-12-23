(comment) @comment @spell

; The scanner hides the leading @ of a directive.
((directive_name) @keyword
  (#offset! @keyword 0 -1 0 0))

(["!" "@"] @keyword
  (#offset! @keyword 0 -1 0 0))

(trim) @punctuation.special

["(" ")"] @punctuation.bracket

["{{" "}}" "{{{" "}}}" "@{{" "@{{{"] @punctuation.special
