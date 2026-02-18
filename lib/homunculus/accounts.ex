defmodule Homunculus.Accounts do
  use Ash.Domain,
    otp_app: :homunculus

  resources do
    resource Homunculus.Accounts.Token
    resource Homunculus.Accounts.User
  end
end
