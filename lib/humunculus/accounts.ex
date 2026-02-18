defmodule Humunculus.Accounts do
  use Ash.Domain,
    otp_app: :humunculus

  resources do
    resource Humunculus.Accounts.Token
    resource Humunculus.Accounts.User
  end
end
