if exists('b:current_syntax')
  finish
endif

runtime! syntax/html.vim
syntax case match

" HTML exposes this cluster inside quoted attributes, tags and script blocks.
syntax cluster htmlPreproc add=edgeExpression,edgeRaw,edgeComment,edgeEscaped,edgeTag
syntax cluster edgeJS contains=@htmlJavaScript,edgeParen,edgeObject,edgeCall
syntax region edgeParen contained transparent matchgroup=edgeDelimiter start="(" end=")" contains=@edgeJS
syntax region edgeObject contained transparent matchgroup=edgeDelimiter start="{" end="}" contains=@edgeJS
syntax match edgeCall contained /[a-zA-Z_$][a-zA-Z0-9_$]*\ze\s*(/
syntax region edgeExpression matchgroup=edgeDelimiter start="{{" end="}}" contains=@edgeJS
syntax region edgeRaw matchgroup=edgeDelimiter start="{{{" end="}}}" contains=@edgeJS
syntax region edgeComment start="{{--" end="--}}" contains=@Spell
syntax region edgeEscaped start="@{{" end="}}" transparent contains=NONE
syntax match edgeTag /^\s*\zs@@\?!\?[a-zA-Z_][a-zA-Z0-9_.-]*/ nextgroup=edgeArguments,edgeTrim skipwhite
syntax region edgeArguments contained matchgroup=edgeDelimiter start="(" end=")" contains=@edgeJS nextgroup=edgeTrim
syntax match edgeTrim contained /\~/
syntax sync fromstart

highlight default link edgeTag Keyword
highlight default link edgeDelimiter Delimiter
highlight default link edgeTrim Special
highlight default link edgeComment Comment
highlight default link edgeCall Function
highlight default link edgeExpression Identifier
highlight default link edgeRaw Identifier
highlight default link edgeArguments Identifier
let b:current_syntax = 'edge'
