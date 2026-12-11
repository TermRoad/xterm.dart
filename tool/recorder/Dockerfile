# Records real programs' terminal output for test/conformance (README.md there). Only used to
# make recordings; the tests and the reference never run these programs.
FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
RUN apk add --no-cache \
      python3=3.14.11-r0 \
      vim=9.2.1352-r0 \
      tmux=3.7c-r0 \
      htop=3.5.3-r0 \
      less=702-r0 \
      ncurses-terminfo-base=6.6_p20260516-r0 \
      ncurses-terminfo=6.6_p20260516-r0
RUN adduser -D -h /home/user user
COPY files/ /home/user/
COPY record.py /usr/local/bin/record.py
RUN chown -R user:user /home/user
USER user
WORKDIR /home/user
ENV TERM=xterm-256color LANG=C.UTF-8 HOME=/home/user
ENTRYPOINT ["python3", "-I", "/usr/local/bin/record.py"]
