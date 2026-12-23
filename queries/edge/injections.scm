; HTML tags and attributes can span several Edge expressions.
((text) @injection.content
  (#set! injection.language "html")
  (#set! injection.combined))

((expression_content) @injection.content
  (#set! injection.language "javascript"))
