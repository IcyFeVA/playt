find_package(Qt6 REQUIRED COMPONENTS Test)

qt_add_executable(tst_playt tst_playt.cpp)
target_link_libraries(tst_playt PRIVATE playt_core playt_coreplugin Qt6::Test)
target_compile_definitions(tst_playt PRIVATE MEDIA_DIR="${CMAKE_CURRENT_BINARY_DIR}/media")

add_test(NAME media COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/make-media.sh ${CMAKE_CURRENT_BINARY_DIR}/media)
set_tests_properties(media PROPERTIES FIXTURES_SETUP media)

# Independent groups, so `ctest -j` can run them side by side.
function(playt_test name)
  add_test(NAME ${name} COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/run-headless.sh $<TARGET_FILE:tst_playt> ${ARGN})
  set_tests_properties(${name} PROPERTIES TIMEOUT 60 FIXTURES_REQUIRED media)
endfunction()
playt_test(playback playsFormats windowWrapsVideo picturesActuallyRender clickPausesAndKeysWork
  scrollingSeeksByHundredths controlsGetOutOfTheWay)
playt_test(loop loopsWholeVideo loopsRangeFromKeys loopsRangeEndingAtTheEnd draggingBracketsSetsRange gifIsALoopingVideo)
playt_test(images-and-files showsImages wheelZoomsImageAtPointer resumesLongVideos rejectsBrokenFiles)
