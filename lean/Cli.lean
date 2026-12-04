import Cli.Keys
import Cli.Line
import Cli.Explain
import Cli.Repl
import Cli.Terminal
import Cli.Checks
import Cli.RuntimeCheck

/-
The command line's library, built around the core (Garo) and kept apart from
it: Garo never imports Cli. Main.lean dispatches the commands; the REPL is
here.
-/
