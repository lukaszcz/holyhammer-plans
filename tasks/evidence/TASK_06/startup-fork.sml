structure hhStartupReviewFork =
struct
  exception LaunchFailure
  val attempted = Synchronized.var "injected reconstruction launch" false
  fun fork _ : Thread.thread =
    (Synchronized.change attempted (fn _ => true); raise LaunchFailure)
end
