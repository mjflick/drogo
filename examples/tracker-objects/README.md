# Tracker, built from module objects

The application of `../tracker`, from the same source files, built the
way a larger project wants: every module is compiled on its own
(`strada -M`), and changing one page recompiles that page and links again.

```
make run        # builds, creates the sandbox, serves http://127.0.0.1:8090/
make reset      # put the sample data back
make check      # ../tracker's 77 curl checks against this build, on both servers
```

There is no source here, and almost no Makefile: it names the application
and includes Drogo's `drogo.mk`, which does the building. The tracker's
10 modules (`../tracker/lib`) are compiled into `build/src`; Drogo's own 14
are compiled once into `../../build/lib` and shared with every other
application built this way. Edit a page in `../tracker/lib` and run `make`
here.

## What a change costs

Measured on this build (2 cores, `-O1`):

| Change | Compiled again | Time |
|---|---|---|
| nothing | nothing | 0.03 s |
| inside a function of any tracker module (`Tracker::Admin`, `Tracker::issues`, `Tracker`, `Tracker::Page`, ...) | that module | 0.5 to 0.8 s, both links included |
| inside a function of a Drogo module | that module | about 2 s |
| a new function, or a changed signature | that module, then the modules that use it | a second pass |
| first build of the application, Drogo's objects already built | the 10 tracker modules, twice | 6 s |
| first build of Drogo's objects (once per checkout and compiler) | its 14 modules, twice | 10 s |

Times are without ccache; with it they are lower. `../tracker` compiles
the whole program, for the library and again for the `HTTP::Server`
binary, whatever changed: 25 s for the same one-page change.

A first build compiles every module twice: the first time there are no
objects to read, so each compile reads the other modules' sources; the
second time it compiles against the objects, and from then on a compile
depends on the other modules' interfaces only.

The first link after a compiler change is slow once (about 30 s): the
entry files are linked with `--module-cache`, which compiles the
standard-library modules they use (`HTTP::Server` and what it uses) and
keeps them in `~/.cache/strada/modules`. Without it every link compiled
them again, 10 s each time.

## How it works

- `strada -M FILE.strada` writes `FILE.o` beside the source. A later
  `use Tracker::issues;` that finds a fresh `Tracker/issues.o` reads the
  object's description of the module and does not parse its source.
- To keep objects out of the source trees, the sources are copied into
  `build/src` (the application's) and `../../build/lib` (Drogo's) and
  compiled there.
- `--deps-interfaces --deps=FILE.d` makes each compile write what its
  object must be rebuilt for. A module known through its object is listed
  by that object's interface stamp (`NAME.o.ifstamp`), which is rewritten
  only when the module's functions, signatures or classes change.
- Modules here use each other (`Tracker` and its subclasses), so make
  cannot be told which stamp comes from which object without a circular
  rule. `mk/modules.mk` runs make over the objects in steps: first the
  modules whose own source changed (so the others then find their objects
  new), then passes until one compiles nothing.
- The two entry files (`../tracker/app_cannoli.strada`,
  `app_http.strada`) are compiled against the objects and link them in.

## Rules for modules that are compiled on their own

- **Name every module you call.** A file that calls `Tracker::Store::find`
  needs `use Tracker::Store;` itself, also when a module it uses already
  uses it. Compiled together with the rest of the program the call works
  without it; compiled on its own, the compiler does not know the
  function's parameters, and a call that passes a hash or a list goes
  wrong at run time without an error at build time.
- **`use Mod ();`** names a module without running its `import`:
  `Drogo::Dispatcher` uses `Drogo::Dispatch` that way.
- **Cannoli must be current.** A library made of module objects applies
  its function attributes after it is loaded, through a runtime call that
  a Cannoli built before 2026-12-24 lacks. The Makefile looks for it and
  serves with `HTTP::Server` when it is missing; rebuild Cannoli with the
  current Strada to get it.
