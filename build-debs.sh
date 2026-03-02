#!/bin/bash
# Build all dummy .deb packages and create a local APT repository
set -e

DEB_DIR="/debs"
PKG_SRC="/packages"

mkdir -p "${DEB_DIR}"

# Create a unique marker file in each package to avoid dpkg file conflicts
for pkg_dir in "${PKG_SRC}"/libgz-cmake*; do
    pkg_name=$(basename "${pkg_dir}")
    # Create a marker file unique to each package
    mkdir -p "${pkg_dir}/usr/share/doc/${pkg_name}"
    echo "${pkg_name} marker" > "${pkg_dir}/usr/share/doc/${pkg_name}/marker.txt"
    # Fix permissions for DEBIAN directory
    chmod 0755 "${pkg_dir}/DEBIAN"
    dpkg-deb --build "${pkg_dir}" "${DEB_DIR}/"
done

# Create a local APT repository
cd "${DEB_DIR}"
dpkg-scanpackages . /dev/null | gzip -9c > Packages.gz
dpkg-scanpackages . /dev/null > Packages

echo "deb [trusted=yes] file://${DEB_DIR} ./" > /etc/apt/sources.list.d/local-test.list
apt-get update -o Dir::Etc::sourcelist=/etc/apt/sources.list.d/local-test.list -o Dir::Etc::sourceparts=/dev/null

echo "All .deb packages built and local repo configured."
