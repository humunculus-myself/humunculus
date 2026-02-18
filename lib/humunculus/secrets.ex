defmodule Humunculus.Secrets do
  use AshAuthentication.Secret

  def secret_for(
        [:authentication, :tokens, :signing_secret],
        Humunculus.Accounts.User,
        _opts,
        _context
      ) do
    Application.fetch_env(:humunculus, :token_signing_secret)
  end
end
