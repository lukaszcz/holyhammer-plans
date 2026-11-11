val _=check "parsed term pack: all tags, field widths and exact offset fallback"
  (D.test_parsed_term_values())
val _=check "parsed term pack: dynamic observer callbacks, errors and interrupts"
  (D.test_parsed_term_hooks())
val _=check "parsed term pack: actual indexed-read charges and work limits"
  (D.test_parsed_term_work())
val _=check "parsed term pack: parse validation, debit and cancellation parity"
  (D.test_parsed_term_errors())
val _=check "parsed term pack: unchanged public wire, counts and malformed data"
  (D.test_parsed_term_public())
