# Development Guide for Homunculus

## Build, Lint, and Test Commands

### Development
```bash
mix compile              # Compile Elixir code
mix test                 # Run all tests
mix precommit            # Run full precommit: compile, deps.unlock, format, test (fixes pending issues)
mix test test/path/to/file_test.exs  # Run a specific test file
mix test --failed         # Run previously failed tests only
mix ash.setup             # Run Ash data layer setup
mix ash.setup --quiet    # Quiet Ash setup
mix "assets.setup"       # Setup Tailwind and esbuild
mix "assets.build"       # Build assets (compile + tailwind + esbuild)
mix "assets.deploy"      # Build and minify assets + digest
```

### Code Style Guidelines

#### UI/UX & Design
- Use Tailwind CSS classes and custom CSS rules for polished interfaces
- Implement subtle micro-interactions (button hover effects, smooth transitions)
- Ensure clean typography, spacing, and layout balance
- Focus on delightful details like hover effects, loading states, and smooth page transitions
- Always use and maintain the correct Tailwind v4 import syntax in app.css
- Never use `@apply` when writing raw CSS
- Always manually write your own Tailwind-based components instead of using frameworks like daisyUI

#### Elixir Code Style
- Always use `mix format` for formatting
- Never nest multiple modules in the same file (causes cyclic dependencies)
- Never use `String.to_atom/1` on user input (memory leak risk)
- Use `Enum.at` for index-based list access, not list[index]
- Rebind variables correctly in block expressions:
  ```elixir
  socket = if condition do
    assign(socket, :key, val)
  end
  ```
- Don't use `map[key]` on structs; use `struct.key` or `Ecto.Changeset.get_field/2`
- For date/time, use built-in libraries (`Time`, `Date`, `DateTime`, `Calendar`)
- Don't add unnecessary dependencies for date/time (use `date_time_parser` package)

#### Phoenix LiveView Code Style
- Always use HEEx files (`~H` syntax) and never `~E` templates
- Always begin LiveView templates with `<Layouts.app flash={@flash} ...>`
- Always use imported components: `<.icon>`, `<.input>`, `<.form>`
- Add unique DOM IDs to forms, buttons, and key elements
- Use `<.link navigate={href}>` and `<.link patch={href}>` instead of deprecated functions
- Never use `<% Enum.each %>` - use `<%= for item <- @collection do %>`
- Use `phx-no-curly-interpolation` annotation for literal curly braces in `<code>` blocks
- Use HEEx HTML comment syntax: `<%!-- comment --%>`
- Always use list syntax `[...]` for class attributes
- Always use `cond` instead of `if/else if`
- Use imported components: `<.icon>`, `<.input>`, `<.form>`

#### Phoenix Framework Guidelines
- Remember Phoenix router `scope` blocks include an optional alias which is prefixed for all routes within the scope
- You never need to create your own `alias` for route definitions! The `scope` provides the alias
- `Phoenix.View` is no longer needed or included with Phoenix
- **Always** pass `current_scope` to `<Layouts.app>` for proper authentication and routing
- Out of the box, `core_components.ex` imports `<.icon>` component for hero icons - **always use it**
- **Always** use imported `<.input>` component when available

#### Phoenix HTML Guidelines
- Phoenix templates always use `~H` or .html.heex files (HEEx), never `~E`
- Always use the imported `Phoenix.Component.form/1` and `Phoenix.Component.inputs_for/1` functions
- When building forms, always use `Phoenix.Component.to_form/2` (`assign(socket, form: to_form(...))`)
- Access forms in templates via `@form[:field]`
- HEEx class attrs support lists, but you must always use list `[...]` syntax
- Always wrap `if`'s inside `{...}` expressions with parens for class attributes

#### Testing Style
- Always use `start_supervised!/1` to start processes in tests
- Never use `Process.sleep/1` or `Process.alive?/1` in tests
- For synchronization, use `Process.monitor/1` and assert on DOWN messages:
  ```elixir
  ref = Process.monitor(pid)
  assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
  ```
- For waiting, use `_ = :sys.get_state/1` to ensure process has handled prior messages
- Always use `Phoenix.LiveViewTest` functions like `element/2`, `has_element/2`
- Never test raw HTML; test against expected elements
- Add unique IDs in templates for reliable testing
- Test outcomes, not implementation details
- Come up with a step-by-step test plan that splits major test cases into small, isolated files
- Be aware that `Phoenix.Component` functions might produce different HTML than expected
- Test against the output HTML structure, not your mental model of what you expect it to be

#### LiveView Streams
- Always use streams for collections to avoid memory issues
- Use `stream/3` with `reset: true` for filtering/pruning
- Streams must have `phx-update="stream"` on parent element
- Streams aren't enumerable - re-fetch data to filter
- Use separate assign for counts, not streams
- Re-stream items when updating content inside streams
- Never use `phx-update="append"` or `phx-update="prepend"`

#### JavaScript Style
- Only use app.js and app.css bundles - no external vendor scripts
- Use colocated hooks with `.Prefix` naming
- Always provide unique DOM IDs with `phx-hook`
- Set `phx-update="ignore"` on hooks that manage their own DOM
- Use `this.pushEvent` and `this.handleEvent` for JS-Phoenix communication
- Always return/rebind socket after `push_event/3`

#### Import and Formatting
- Phoenix LiveView HTMLFormatter is enabled in `.formatter.exs`
- HEEx files automatically formatted on save
- Ash formatter enabled for Ash-related code
- Format all code with `mix format` before committing
- Dependencies: Use `:req` for HTTP, not `:httpoison`, `:tesla`, `:httpc`

#### Naming Conventions
- Module names: PascalCase (e.g., `HomunculusWeb.UserLive`)
- Function names: snake_case (e.g., `list_users/1`)
- Variable names: snake_case (e.g., `user_data`)
- Boolean predicates: question mark suffix (e.g., `is_valid?/1`, `can_edit?/2`)
- Private functions: underscore prefix (e.g., `_internal_helper/2`)
- HTTP client: Use `Req` package for all HTTP requests
- Always check Mix docs before using tasks (`mix help task_name`)

#### Error Handling
- Always handle HTTP responses with proper error checking
- Use `try/catch` for external API calls when appropriate
- Use `Ecto.Multi` for atomic database operations
- Always validate user input before processing
- Log errors with appropriate context using `Logger.error/2`
- Handle Ecto changesets with proper validation errors
- For async jobs, use Oban and ensure proper error handling in job workers

#### Additional Guidelines
- Always import necessary modules in the proper order (base types, data structures, specific modules)
- Use pattern matching for clean, concise code
- Prefer `with` statement for sequential operations with error handling
- Use `case` for conditional branching over `if/else if`
- Use `Enum` functions for collections over `List` functions when possible
- Always close resources properly (File streams, connections, etc.)
- Use `Enum.at/2` for safe list access instead of `list[i]`
- For database queries, prefer Ash operations over raw Ecto queries when possible
- OTP primitives like `DynamicSupervisor` and `Registry` require names in child specs
