class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAIL_FROM", "SnailR <relance@snailr.local>")
  layout "mailer"
end
