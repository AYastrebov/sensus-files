# The build is the kit's: kit/app.mk has the targets (make, make test, make run, make shots, make dist).
# make test ONLY="page logic"   only these two
# make KIT=../sensus-kit        with a kit that is being changed, instead of the pinned one
KIT ?= kit
include $(KIT)/app.mk
