# The tracker of ../tracker, built from module objects (strada -M): every
# module is compiled on its own, and a change to one page recompiles that
# page's object and links again. Same sources, same application.
#
#   make            build build/tracker.so (Cannoli) and build/tracker_http
#   make run        start the sandbox on http://127.0.0.1:8090/
#   make reset      put the sample data back
#   make check      ../tracker's curl checks against this build
#   make clean      remove build/ and the sandbox data
#
# Overridable: STRADA, CANNOLI, PORT, CHECK_PORT, DATA, JOBS, OPT,
#   SERVER=cannoli|http  (default: Cannoli when it can load the library)

APP         ?= ../tracker
DROGO       ?= ../..
STRADA_TREE ?= $(HOME)/p/strada-lang
STRADA      ?= $(shell test -x $(STRADA_TREE)/strada && echo $(STRADA_TREE)/strada || echo strada)
CANNOLI     ?= $(HOME)/p/cannoli/cannoli
PORT        ?= 8090
CHECK_PORT  ?= 18091
DATA        ?= var/sandbox.json
JOBS        ?= $(shell nproc 2>/dev/null || echo 2)
OPT         ?= -O1

# A library made of module objects applies its function attributes after
# it is loaded, through a runtime call that a Cannoli built before
# 2026-12-24 does not have. Such a Cannoli cannot load it: use HTTP::Server.
CANNOLI_OK := $(shell test -x $(CANNOLI) && nm -D $(CANNOLI) 2>/dev/null | grep -q ' strada_attr_defer$$' && echo yes)
SERVER     ?= $(if $(CANNOLI_OK),cannoli,http)

# ---------------------------------------------------------------- modules
#
# A module's object is written beside its source, and `use Tracker::issues;`
# finds Tracker/issues.o beside Tracker/issues.strada. To keep objects out
# of the source trees, the application's modules and Drogo's are copied
# into one tree, build/src, and compiled there. (A project of its own
# would compile its sources where they are and skip the copying.)

SRC := build/src

APP_MODULES   := $(patsubst $(APP)/lib/%,%,$(shell find $(APP)/lib -name '*.strada'))
DROGO_MODULES := $(patsubst $(DROGO)/lib/%,%,$(shell find $(DROGO)/lib -name '*.strada'))
MODULES       := $(APP_MODULES) $(DROGO_MODULES)
SOURCES       := $(MODULES:%=$(SRC)/%)
OBJECTS       := $(SOURCES:.strada=.o)

# Objects are rebuilt when the compiler changes.
COMPILER_ID := $(firstword $(wildcard $(STRADA_TREE)/stradac.id))

.PHONY: all run sandbox reset check clean
.SECONDARY: $(SOURCES)

all: build/tracker.so build/tracker_http

$(SRC)/%.strada: $(APP)/lib/%.strada
	@mkdir -p $(dir $@)
	@cp $< $@

$(SRC)/%.strada: $(DROGO)/lib/%.strada
	@mkdir -p $(dir $@)
	@cp $< $@

# One module, one object. Every source is in place before any compile: a
# compile reads the modules its file uses.
#
# --deps-interfaces writes, for each object, what it must be rebuilt for
# (build/deps/NAME.d, included below): a module it knew through that
# module's object is listed by the object's interface stamp, which changes
# only when the module's functions, signatures or classes do. So a change
# inside a function body rebuilds one object, and a changed signature
# rebuilds the modules that use it.
$(SRC)/%.o: $(SRC)/%.strada $(COMPILER_ID) | $(SOURCES)
	@echo $@ >> build/rebuilt.flag
	@echo "  compile  $*"
	@mkdir -p $(dir build/deps/$*.d)
	@$(STRADA) -M $(OPT) -L $(SRC) --deps-interfaces --deps=build/deps/$*.d $<

# The objects are brought up to date by a sub-make, in parallel, before
# this make looks at them. It runs in passes until one rebuilds nothing:
# a build may rewrite its interface stamp, which other objects depend on,
# and each pass is a new make that looks at the stamps again. (Modules use
# each other here, Tracker and Tracker::issues for one, so no rule can tie
# a stamp to its object.)
ifndef OBJECTS_SUBMAKE
.PHONY: objects-parallel
objects-parallel:
	@mkdir -p build
	@n=0; while [ $$n -lt 8 ]; do : > build/rebuilt.flag; \
	  $(MAKE) --no-print-directory -j$(JOBS) OBJECTS_SUBMAKE=1 objects || exit 1; \
	  [ -s build/rebuilt.flag ] || break; n=$$((n+1)); done
$(OBJECTS): | objects-parallel
else
.PHONY: objects
objects: $(OBJECTS)
	@:
endif

ifeq ($(filter clean,$(MAKECMDGOALS)),)
-include $(MODULES:%.strada=build/deps/%.d)
endif

# ------------------------------------------------------------------- link
#
# The entry files are compiled against the objects: `use Tracker;` finds
# build/src/Tracker.o, and the objects it names in turn are linked in.

build/tracker.so: $(APP)/app_cannoli.strada $(OBJECTS)
	@echo "  link     $@"
	@$(STRADA) --shared $(OPT) -L $(SRC) $(APP)/app_cannoli.strada -o $@

build/tracker_http: $(APP)/app_http.strada $(OBJECTS)
	@echo "  link     $@"
	@$(STRADA) $(OPT) -L $(SRC) $(APP)/app_http.strada -o $@

# ---------------------------------------------------------------- sandbox

$(DATA): | build/tracker_http
	@mkdir -p $(dir $(DATA))
	@TRACKER_DATA=$(DATA) ./build/tracker_http --seed

sandbox: $(DATA)

reset: build/tracker_http
	@mkdir -p $(dir $(DATA))
	@TRACKER_DATA=$(DATA) ./build/tracker_http --seed

ifeq ($(SERVER),cannoli)
run: build/tracker.so sandbox
	@echo "Tracker sandbox: http://127.0.0.1:$(PORT)/   (Cannoli; Ctrl-C stops it)"
	@echo "Sign in as ada, grace, linus or admin: there are no passwords."
	@TRACKER_DATA=$(DATA) $(CANNOLI) --library ./build/tracker.so --dev -p $(PORT)
else
run: build/tracker_http sandbox
	@echo "Sign in as ada, grace, linus or admin: there are no passwords. Ctrl-C stops it."
	@TRACKER_DATA=$(DATA) ./build/tracker_http $(PORT)
endif

check: all
	@BUILD=$(CURDIR)/build CHECK_PORT=$(CHECK_PORT) \
	  CANNOLI=$(if $(CANNOLI_OK),$(CANNOLI),/no-cannoli-that-can-load-module-objects) $(APP)/check.sh

clean:
	rm -rf build var
