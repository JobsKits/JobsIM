cmake_minimum_required(VERSION 3.21)
if(NOT DEFINED OUT OR NOT IS_ABSOLUTE "${OUT}")
    message(FATAL_ERROR "Pass -DOUT=<absolute path to Source.tar.gz>")
endif()
# Archive only the reproducible demo inputs. Exclude build trees and local caches.
set(inputs
    CMakeLists.txt Dependencies.cmake LICENSE ThirdPartyNotices.txt
    Core/Database.cpp Core/Dispatcher.cpp Core/Internal.hpp Include/jmdb.h
    Tests/Example.cpp Tests/Contract.cpp Tests/Support.hpp Tests/Sync.hpp
    Bridges/Web/Mobile.cpp Bridges/Web/Worker.mjs Bridges/Web/Demo.mjs
    Bridges/iOS/JMDBConnection.h Bridges/iOS/JMDBConnection.m
    Demo/CMakeLists.txt Demo/Demo.cpp Demo/JNI.cpp Demo/Harmony.cpp Demo/Contract.cpp
    Demo/include/jmdb_demo.h Demo/include/module.modulemap Demo/Package.cmake Demo/README.md)
execute_process(COMMAND "${CMAKE_COMMAND}" -E tar czf "${OUT}" --format=gnutar
    "--mtime=2026-12-15 00:00:00 UTC" -- ${inputs}
    WORKING_DIRECTORY "${CMAKE_CURRENT_LIST_DIR}/.." COMMAND_ERROR_IS_FATAL ANY)
