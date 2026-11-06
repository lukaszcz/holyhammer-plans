structure PublicPreflight =
struct
  val _ = ignore GlobalPublicFixture.after
  val _ = print ("PUBLIC_BOOT_NAMES=" ^
                 String.concatWith "," (TheoryReader.bootstrap_names ()) ^ "\n")
end
