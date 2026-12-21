cmake_minimum_required(VERSION 3.21)
if(NOT OUT OR NOT IS_ABSOLUTE "${OUT}")
    message(FATAL_ERROR "Set OUT to an absolute scratch build directory")
endif()
if(SIMULATOR)
    set(sdk iphonesimulator)
    set(target arm64-apple-ios15.0-simulator)
else()
    set(sdk iphoneos)
    set(target arm64-apple-ios15.0)
endif()
get_filename_component(root "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)
execute_process(COMMAND xcrun --sdk ${sdk} --show-sdk-path OUTPUT_VARIABLE sysroot
    OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
set(dir "${OUT}/${sdk}")
execute_process(COMMAND "${CMAKE_COMMAND}" -S "${root}" -B "${dir}" -DCMAKE_SYSTEM_NAME=iOS
    "-DCMAKE_OSX_SYSROOT=${sysroot}" -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0
    -DJMDB_TESTS=OFF -DCMAKE_BUILD_TYPE=Release "-DJMDB_DEPS_DIR=${JMDB_DEPS_DIR}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${CMAKE_COMMAND}" --build "${dir}" --parallel 3 COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun --sdk ${sdk} swiftc -swift-version 6 -sdk "${sysroot}" -target ${target}
    -parse-as-library -import-objc-header JMDBConnection.h JobsMobileDB.swift Tests/AppleSmoke.swift
    -L "${dir}" -ljmdb_apple -ljmdb -lc++ -lsqlite3 -o "${dir}/AppleSmoke"
    WORKING_DIRECTORY "${CMAKE_CURRENT_LIST_DIR}" COMMAND_ERROR_IS_FATAL ANY)
if(SIMULATOR)
    execute_process(COMMAND xcrun simctl spawn "${SIMULATOR}" "${dir}/AppleSmoke" COMMAND_ERROR_IS_FATAL ANY)
else()
    message(STATUS "Device slice linked only. Sign and run in an iOS test host to verify a physical device.")
endif()
