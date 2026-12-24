# Tracker

A small issue tracker: a complete Drogo application in several modules
whose classes subclass each other.

```
make run        # builds, creates the sandbox, serves http://127.0.0.1:8090/
make reset      # put the sample data back
make check      # 35 curl checks, on HTTP::Server and under Cannoli
```

`make run` serves it with Cannoli when `~/p/cannoli/cannoli` exists
(`CANNOLI=...`), otherwise with Strada's own `HTTP::Server`
(`make run SERVER=http` forces that). `PORT=8091 make run` picks another
port. Sign in as `ada`, `grace`, `linus` or `admin`; there are no
passwords. The sandbox is one JSON file, `var/sandbox.json`: what you add
stays until `make reset`.

It needs a Strada with function attributes and `use` calling `import`
(2026-12-24 or later). The Makefile uses `~/p/strada-lang/strada` when
that exists, else `strada` from the PATH (`STRADA=...`).

## The classes

```
Tracker::Page                 layout, escaping, user, fields, redirect   (plain class)
  Tracker                     /  /login  /logout  /status/health         (dispatch class)
    Tracker::issues           /issues/  /issues/create  /issues/12  /issues/12/close
      Tracker::issues::export /issues/export/ (CSV stream)  /issues/export/json
    Tracker::api              /api/   and a catch-all for unknown API paths
      Tracker::api::issues    /api/issues/  /api/issues/12
    Tracker::Admin            /admin/  /admin/reset  /admin/boom
Tracker::Store                the JSON file (not a page class)
```

What each one shows:

- **`Tracker`** has the one `use Drogo::Dispatch (...)` line of the
  application, and the hooks every request runs through: `init` (reads the
  sign-in cookie), `cleanup` (writes a log line), `error`, `bad_dispatch`.
  Its subclasses are dispatch classes because they extend it; their
  functions carry attributes with no further set-up.
- **`Tracker::issues`** is found by its name: `/issues/...` looks in
  `Tracker::issues`. `:Index`, `:Action` and `:ActionRegex` with captures.
- **`Tracker::issues::export`** is a subclass of a subclass. It adds two
  actions and calls its parent's `matching()`. The CSV is sent with
  `start_stream`.
- **`Tracker::Admin`** guards all its pages with one `before_action`,
  which Drogo runs before every action of the class.
- **`Tracker::api`** overrides `init` (calling `SUPER::init`) and `error`,
  so its whole part of the tree answers in JSON. Its `:ActionRegex('^.+$')`
  catches unknown API paths: Drogo asks the deepest class first and walks
  back, so `Tracker::api::issues` is asked before it.
- **`Tracker::Admin`** is reached through `mapping => { admin =>
  "Tracker::Admin" }`, for a class that is not named by its path.
- **`section()`** is overridden in each branch; the inherited layout calls
  it to mark the current navigation entry.

`app_cannoli.strada` and `app_http.strada` are the two entry points, a
dozen lines each.
