"""INERT source transformer: four once-per-prepare nested coarse spans."""
REPLACEMENTS = [
    ("        val _ = check_layout meter arena",
     '        val _ = hhRestoreCoarse.run "layout" (fn()=>\n'
     '          check_layout meter arena)'),
    ("        val payload = payload_preflight meter arena view",
     '        val payload = hhRestoreCoarse.run "length-preflight" (fn()=>\n'
     '          payload_preflight meter arena view)'),
    ("""          val size = case keys of NONE=>logical_size meter arena view
            | SOME keys=>logical_size_packed meter arena view
                keys (#lookup builder)""",
     """          val size = hhRestoreCoarse.run "logical-size" (fn()=>
            case keys of NONE=>logical_size meter arena view
              | SOME keys=>logical_size_packed meter arena view
                  keys (#lookup builder))"""),
    ("""            val values=case packed of NONE=>canonical_ranks meter arena view
              | SOME keys=>canonical_ranks_by meter
                  (Vector.length(#lengths keys)) (packed_compare keys)""",
     """            val values=hhRestoreCoarse.run "canonical-ranks" (fn()=>
              case packed of NONE=>canonical_ranks meter arena view
                | SOME keys=>canonical_ranks_by meter
                    (Vector.length(#lengths keys)) (packed_compare keys))""")
]


def instrument_prepare_spans(text):
    for old, new in REPLACEMENTS:
        assert text.count(old) == 1, (old, text.count(old))
        text = text.replace(old, new)
    return text
