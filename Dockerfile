FROM ubuntu:noble

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y dpkg-dev && \
    rm -rf /var/lib/apt/lists/*

COPY packages/ /packages/
COPY build-debs.sh /build-debs.sh
COPY run-tests.sh /run-tests.sh
RUN chmod +x /build-debs.sh /run-tests.sh

RUN /build-debs.sh

CMD ["/run-tests.sh"]
