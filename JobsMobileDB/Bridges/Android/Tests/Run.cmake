cmake_minimum_required(VERSION 3.21)

# The probe uses a single connected ARM64 emulator or a development device.
if(NOT MODE MATCHES "^(emulator|device)$" OR NOT IS_ABSOLUTE "${OUTPUT}")
    message(FATAL_ERROR "Specify -DMODE=emulator or device and -DOUTPUT=<absolute temporary build directory>")
endif()
function(run)
    execute_process(COMMAND ${ARGV} TIMEOUT 240 COMMAND_ERROR_IS_FATAL ANY)
endfunction()
set(sdk "$ENV{ANDROID_HOME}")
set(ndk "$ENV{ANDROID_NDK_HOME}")
set(kotlin "$ENV{KOTLIN_HOME}")
foreach(tool IN ITEMS "${sdk}/platform-tools/adb" "${sdk}/platforms/android-36/android.jar"
                      "${sdk}/build-tools/37.0.0/d8" "${ndk}/build/cmake/android.toolchain.cmake"
                      "${kotlin}/bin/kotlinc" "${kotlin}/lib/kotlinx-coroutines-core-jvm.jar")
    if(NOT EXISTS "${tool}")
        message(FATAL_ERROR "Missing tool or dependency: ${tool}")
    endif()
endforeach()

set(adb "${sdk}/platform-tools/adb")
if(DEFINED SERIAL AND NOT SERIAL STREQUAL "")
    list(APPEND adb -s "${SERIAL}")
elseif(MODE STREQUAL "emulator")
    list(APPEND adb -e)
else()
    list(APPEND adb -d)
endif()
function(prop key variable)
    execute_process(COMMAND ${adb} shell getprop "${key}" OUTPUT_VARIABLE property
                    OUTPUT_STRIP_TRAILING_WHITESPACE TIMEOUT 10 COMMAND_ERROR_IS_FATAL ANY)
    set(${variable} "${property}" PARENT_SCOPE)
endfunction()
prop(ro.kernel.qemu virtual)
prop(ro.build.version.sdk api)
prop(ro.product.cpu.abilist abis)
if((MODE STREQUAL "emulator" AND NOT virtual STREQUAL "1") OR
   (MODE STREQUAL "device" AND virtual STREQUAL "1"))
    message(FATAL_ERROR "Wrong device type for MODE")
endif()
if(NOT abis MATCHES "arm64-v8a" OR NOT api MATCHES "^[0-9]+$" OR api LESS 26)
    message(FATAL_ERROR "Requires arm64-v8a and API 26 or higher")
endif()
message(STATUS "Target: ${MODE}, API ${api}, ${abis}")

get_filename_component(src "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
set(code "${src}/src/main/java/com/jobs/mobiledb")
set(stubs "${sdk}/platforms/android-36/android.jar")
set(coroutines "${kotlin}/lib/kotlinx-coroutines-core-jvm.jar")
set(classes "${OUTPUT}/Classes")
file(MAKE_DIRECTORY "${classes}")
run("${CMAKE_COMMAND}" -S "${src}" -B "${OUTPUT}/Native" -DCMAKE_BUILD_TYPE=Release
    "-DJMDB_DEPS_DIR=${JMDB_DEPS_DIR}" "-DCMAKE_TOOLCHAIN_FILE=${ndk}/build/cmake/android.toolchain.cmake"
    -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26 -DANDROID_STL=c++_static)
run("${CMAKE_COMMAND}" --build "${OUTPUT}/Native" --parallel 3 --target jmdb_jni)
run(javac --release 11 -cp "${stubs}" -d "${classes}" "${code}/JobsMobileDB.java")
run("${kotlin}/bin/kotlinc" -jvm-target 11 -cp "${classes}:${stubs}:${coroutines}" -d "${classes}"
    "${code}/Coroutines.kt" "${CMAKE_CURRENT_LIST_DIR}/Smoke.kt")
run(jar cf "${OUTPUT}/probe.jar" -C "${classes}" .)
run("${sdk}/build-tools/37.0.0/d8" --release --min-api 26 --lib "${stubs}" --output "${OUTPUT}"
    "${OUTPUT}/probe.jar" "${kotlin}/lib/kotlin-stdlib.jar" "${coroutines}")

# Create a new private directory, never reuse a caller-provided path on device.
string(RANDOM LENGTH 16 ALPHABET "0123456789abcdef" token)
set(dir "/data/local/tmp/jmdb-${token}")
run(${adb} shell mkdir -m 700 "${dir}")
message(STATUS "Temporary test directory: ${dir}")
run(${adb} push "${OUTPUT}/Native/libjmdb_jni.so" "${OUTPUT}/classes.dex" "${dir}/")
run(${adb} shell chmod 500 "${dir}/classes.dex" "${dir}/libjmdb_jni.so")
execute_process(COMMAND ${adb} shell
    "CLASSPATH=${dir}/classes.dex LD_LIBRARY_PATH=${dir} app_process -Djava.library.path=${dir} /system/bin com.jobs.mobiledb.SmokeKt ${dir}/test.db"
    OUTPUT_VARIABLE result RESULT_VARIABLE status TIMEOUT 60)
message(STATUS "${result}")
if(NOT status STREQUAL "0" OR NOT result MATCHES "^JNI_OK ")
    message(FATAL_ERROR "Probe failed (${status}). Diagnostic files retained in ${dir}")
endif()
run(${adb} shell rm -f "${dir}/test.db" "${dir}/test.db.owner" "${dir}/test.db-wal" "${dir}/test.db-shm"
                       "${dir}/libjmdb_jni.so" "${dir}/classes.dex")
run(${adb} shell rmdir "${dir}")
