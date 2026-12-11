# libvterm, the reference terminal for test/conformance (README.md). Pinned: the base image by
# digest, the packages by version. When Alpine stops serving a build, bump it on purpose.
FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
RUN apk add --no-cache gcc=15.2.0-r5 musl-dev=1.2.6-r3 libvterm-dev=0.3.3-r0
COPY vtdump.c /src/vtdump.c
RUN gcc -std=c11 -O2 -Wall -Wextra -Werror -o /usr/local/bin/vtdump /src/vtdump.c -lvterm
ENTRYPOINT ["/usr/local/bin/vtdump"]
