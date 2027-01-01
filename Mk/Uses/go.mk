# Support for programs build with the Go compiler
#
# Feature:	golang
# Usage:	USES=go
# Valid ARGS:   none, modules, no_targets
#
# (none)        Build in GOPATH mode
# modules       Build in native, modules-aware mode (most Go ports use this)
# no_targets	Use this when an app has its own make/cmake files that call Go.
#		Sets up the build environment (GO_ENV, GO_BUILDFLAGS, etc.) but
#		does not create make(1) targets.
#
# To overide the definitions below use ${FILESDIR}/special.mk which is included
# before this go.mk file is.

.if !defined(_INCLUDE_USES_GO_MK)
_INCLUDE_USES_GO_MK=	yes

# -----------------------------------------------------
# Incorporated in ravenadm
# -----------------------------------------------------
# BUILD_DEPENDS+=	golang:single:std
# -----------------------------------------------------

# location of the source directory
GO_GOPATH= ${WRKSRC}

# The name of the package when building in GOPATH mode.  This
# is the directory that will be created in ${GOPATH}/src.
# It is not used when building in modules-aware mode.
GO_PKGNAME?= ${NAMEBASE}

# The packages to build. GO_TARGET can also be a tuple in the form package:path
# where path can be either a simple filename or a full path starting with ${PREFIX}.
GO_TARGET?= ${GO_PKGNAME}

# Additional LDFLAGS variables to be passed to the `go build` command
GO_LDFLAGS?=

# Additional build arguments to be passed to the `go build` command
.  if !defined(PIE_UNSAFE) && defined(WITH_PIE) && ${ARCH_STANDARD} == x86_64
GO_BUILDFLAGS+= -buildmode=pie
.  else
GO_BUILDFLAGS+= -buildmode=exe
.  endif
GO_BUILDFLAGS+= -v -trimpath
.  if !defined(WITH_DEBUG) && empty(GO_BUILDFLAGS:M-ldflags*)
GO_BUILDFLAGS+=	-ldflags '-s ${GO_LDFLAGS}'
.  endif
GO_BUILDFLAGS+=	-buildvcs=false

# Additional LDFLAGS variables to be passed to the C compiler by go compiler
CGO_LDFLAGS?=
CGO_LDFLAGS+= -L${LOCALBASE}/lib

# Additional CFLAGS variables to be passed to the C compiler by go compiler
CGO_CFLAGS?=
CGO_CFLAGS+= -I${LOCALBASE}/include

# This controls whether the Go toolchain can build code that uses cgo, the
# bridge between Go and C (value of 0 (false) or 1 (true))
CGO_ENABLED?= 1

# GO_GOPROXY tells Go where to fetch modules that aren't available locally.
# Use a proxy URL, "direct" to fetch from upstream repositories, or "off"
# to disable module downloads.
GO_GOPROXY?= off

# GO_GOSUMDB selects the Go module checksum database (default: sum.golang.org).
# Set it to "off" to disable database lookups. Go still checks any
# checksums already recorded in go.sum.
GO_GOSUMDB?= off

# There is only one Go compiler in Ravenports right now
GO_CMD=	${LOCALBASE}/bin/go

# GOBIN is the absolute directory where "go install" puts executables.
# If unset, Go uses the first GOPATH entry's bin directory (usually $HOME/go/bin).
# It does not affect "go build" output or where modules are downloaded.
GO_WRKDIR_BIN=	${WRKDIR}/bin

GO_ENV+=	CGO_ENABLED=${CGO_ENABLED} \
		CGO_CFLAGS="${CGO_CFLAGS}" \
		CGO_LDFLAGS="${CGO_LDFLAGS}" \
		GOTMPDIR="${WRKDIR}" \
		GOPROXY="${GO_GOPROXY}"

.  if ${go_ARGS:Mmodules}
GO_BUILDFLAGS+=	-mod=vendor
GO_GOPATH=	${DISTDIR}${DIST_SUBDIR}
GO_WRKSRC=	${WRKSRC}
GO_ENV+=	GOPATH="${GO_GOPATH}" \
		GOBIN="${GO_WRKDIR_BIN}" \
		GO111MODULE=on \
		GOFLAGS=-modcacherw \
		GOSUMDB=${GO_GOSUMDB}
.  else
GO_GOPATH=	${WRKDIR}
GO_WRKSRC=	${WRKDIR}/src/${GO_PKGNAME}
GO_ENV+=	GOPATH="${GO_GOPATH}" \
		GOBIN="" \
		GO111MODULE=off
.  endif


.  if !target(do-build) && empty(go_ARGS:Mno_targets)
do-build:
	(cd "${GO_WRKSRC}" || exit 1; \
	for t in ${GO_TARGET}; do \
		out=$$(${BASENAME} $$(${ECHO_CMD} "$${t}" | \
			${SED} -Ee 's/^[^:]*:([^:]+).*$$/\1/' -e 's/^\.$$/${NAMEBASE}/')); \
		pkg=$$(${ECHO_CMD} "$${t}" | \
			${SED} -Ee 's/^([^:]*).*$$/\1/' -e 's/^${NAMEBASE}$$/./'); \
		${ECHO_MSG} "===>  Building $${out} from $${pkg}"; \
		${SETENVI} ${WRK_ENV} ${MAKE_ENV} ${GO_ENV} GOMAXPROCS=${MAKE_JOBS_NUMBER} \
			${GO_CMD} build ${GO_BUILDFLAGS} \
			-o "${GO_WRKDIR_BIN}/$${out}" "$${pkg}" || exit 1; \
	done)
.  endif


.  if !target(do-install) && empty(go_ARGS:Mno_targets)
do-install:
	@for t in ${GO_TARGET}; do \
		dst=$$(${ECHO_CMD} "$${t}" | \
			${SED} -Ee 's/^[^:]*:([^:]+).*$$/\1/' -e 's/^\.$$/${NAMEBASE}/'); \
		src=$$(${BASENAME} "$${dst}"); \
		case "$${dst}" in \
			/*) dst="${STAGEDIR}$${dst}" ;; \
			 *) dst="${STAGEDIR}${PREFIX}/bin/$${src}" ;; \
		esac; \
		${MKDIR} "$$(${DIRNAME} "$${dst}")" || exit 1; \
		${ECHO_MSG} "===>  Installing $${src} as $${dst}"; \
		${INSTALL_PROGRAM} "${GO_WRKDIR_BIN}/$${src}" "$${dst}" || exit 1; \
	done
.  endif

_USES_extract+=		668:vendor-relocation

.  if !target(vendor-relocation)
vendor-relocation:
	@if [ -d "${WRKDIR}/vendor" ]; then \
		if [ -e "${WRKSRC}/vendor" ] || [ -L "${WRKSRC}/vendor" ]; then \
			${ECHO_MSG} "vendor-relocation: destination already exists" >&2; \
			exit 1; \
		fi; \
		mv "${WRKDIR}/vendor" "${WRKSRC}/vendor" && \
			${ECHO_MSG} "===>  Relocated vendor directory to ${WRKSRC}"; \
	fi
.  endif

.endif    # _INCLUDE_USES_GO_MK
