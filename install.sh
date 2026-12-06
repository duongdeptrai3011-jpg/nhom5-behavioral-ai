#!/bin/bash
set -e
cd "$(dirname "$0")"
./check_environment.sh
./setup.sh
echo "Dependencies Flutter đã sẵn sàng."
