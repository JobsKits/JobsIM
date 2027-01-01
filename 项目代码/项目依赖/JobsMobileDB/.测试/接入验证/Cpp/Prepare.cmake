# Mirror the portable SDK layout inside the build tree only. configure_file keeps rebuilds incremental.
function(jmdb_prepare_demo stage)
    set(demo "${CMAKE_CURRENT_FUNCTION_LIST_DIR}")
    set(core "${demo}/../../../项目代码")
    foreach(item IN ITEMS
            CMakeLists.txt Dependencies.cmake LICENSE ThirdPartyNotices.txt
            Core/Database.cpp Core/Dispatcher.cpp Core/Internal.hpp Include/jmdb.h
            Tests/Example.cpp Tests/Contract.cpp Tests/Support.hpp Tests/Sync.hpp
            Bridges/Web/Mobile.cpp Bridges/Web/Worker.mjs Bridges/Web/Demo.mjs Bridges/Web/OPFS.js
            Bridges/iOS/JMDBConnection.h Bridges/iOS/JMDBConnection.m)
        configure_file("${core}/${item}" "${stage}/${item}" COPYONLY)
    endforeach()
    foreach(item IN ITEMS Demo.cpp JNI.cpp Harmony.cpp Contract.cpp include/jmdb_demo.h include/module.modulemap)
        configure_file("${demo}/${item}" "${stage}/Demo/${item}" COPYONLY)
    endforeach()
    foreach(item IN ITEMS CMakeLists.txt Package.cmake README.md)
        configure_file("${demo}/Archive/${item}.in" "${stage}/Demo/${item}" COPYONLY)
    endforeach()
endfunction()
