# Retained bulk source003 fixture API correction review

APPROVED; no open source findings. SOURCE9deaaab4d3f51185005d12b305c929e5eb3842f7f3b9fcb87cd332c1861e6620
all eleven pins verified. The selftest differs from approved source002 ONLY
by Thread.Thread.interrupt/self -> Thread.interrupt/self on the asynchronous
fault injection line. Current src/portableML/poly/ConcIsaLib.sml defines
structure Thread = Thread.Thread, confirming the in-scope API; existing
passing fixture hooks use that same form. The genuine self-interruption,
trigger/cause/balance/retry assertions, original352 plus five labels, V1/V2
magic/route controls and prior-state usability assertions are unchanged.
Product3821bbcd remains exactly corrected core002, and runner17cdd872 is
unchanged. The previous source review missed this fixture API mismatch; the
actual compile failure is retained and must not count as a357 functional pass.
Native003 execution audit remains required; no reviewer native was run.
