cmake_minimum_required(VERSION 3.18.1)
project(whisper_jni LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# If whisper.cpp is vendored at android/app/src/main/cpp/whisper.cpp, build and
# link it directly. Otherwise build the safe stub so Gradle never fails offline.
set(WHISPER_DIR "${CMAKE_CURRENT_SOURCE_DIR}/whisper.cpp")

add_library(whisper_jni SHARED whisper_jni.cpp)

if(EXISTS "${WHISPER_DIR}/include/whisper.h")
    message(STATUS "Building whisper_jni with local whisper.cpp at ${WHISPER_DIR}")
    set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
    set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
    set(GGML_CUDA OFF CACHE BOOL "" FORCE)
    set(GGML_VULKAN OFF CACHE BOOL "" FORCE)
    set(WHISPER_BUILD_TESTS OFF CACHE BOOL "" FORCE)
    set(WHISPER_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
    set(WHISPER_BUILD_SERVER OFF CACHE BOOL "" FORCE)
    # Force high-speed optimization flags even in Debug builds so lecture
    # transcription does not run 4x-10x slower under -O0.
    set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -O3 -DNDEBUG")
    set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -O3 -DNDEBUG")
    if(ANDROID_ABI STREQUAL "arm64-v8a")
        set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -march=armv8.2-a+fp16+dotprod")
        set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -march=armv8.2-a+fp16+dotprod")
    endif()
    add_subdirectory("${WHISPER_DIR}" whisper_build)
    target_compile_definitions(whisper_jni PRIVATE OH_HAS_WHISPER=1)
    target_compile_options(whisper_jni PRIVATE -O3 -DNDEBUG)
    target_include_directories(whisper_jni PRIVATE "${WHISPER_DIR}/include")
    target_link_libraries(whisper_jni PRIVATE whisper log)
else()
    message(STATUS "whisper.cpp not vendored; building guarded whisper_jni stub")
    target_compile_definitions(whisper_jni PRIVATE OH_HAS_WHISPER=0)
    target_link_libraries(whisper_jni PRIVATE log)
endif()
