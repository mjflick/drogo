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
# The building is Drogo's drogo.mk; what is here is the tracker's own.
# Overridable: STRADA, CANNOLI, PORT, CHECK_PORT, DATA, JOBS, OPT,
#   SERVER=cannoli|http  (default: Cannoli when it can load the library)

DROGO         = ../..
APP           = tracker
LIB           = ../tracker/lib
CANNOLI_ENTRY = ../tracker/app_cannoli.strada
HTTP_ENTRY    = ../tracker/app_http.strada

CHECK_PORT ?= 18091
DATA       ?= var/sandbox.json

# The style sheet is in the application's own directory, which is not the
# one the server is started in here.
RUN_ENV  = TRACKER_DATA=$(DATA) TRACKER_PUBLIC=../tracker/public
RUN_DEPS = sandbox
RUN_NOTE = Sign in as ada, grace, linus or admin, password: sandbox
CLEAN    = var

include $(DROGO)/drogo.mk

.PHONY: sandbox reset check

$(DATA): | build/tracker_http
	@mkdir -p $(dir $(DATA))
	@TRACKER_DATA=$(DATA) ./build/tracker_http --seed

sandbox: $(DATA)

reset: build/tracker_http
	@mkdir -p $(dir $(DATA))
	@TRACKER_DATA=$(DATA) ./build/tracker_http --seed

check: all
	@BUILD=$(CURDIR)/build CHECK_PORT=$(CHECK_PORT) \
	  CANNOLI=$(if $(CANNOLI_OK),$(CANNOLI),/no-cannoli-that-can-load-module-objects) ../tracker/check.sh
