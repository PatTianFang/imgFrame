# The standard runner directory stays usable by Flutter. Only ship the wrapper.
set(archive "${portable_dir}/FrameStudio.zip")
set(compiler "$ENV{SystemRoot}/Microsoft.NET/Framework64/v4.0.30319/csc.exe")
file(MAKE_DIRECTORY "${portable_dir}")
foreach(runtime IN ITEMS msvcp140.dll vcruntime140.dll vcruntime140_1.dll)
  if(NOT EXISTS "${bundle_dir}/${runtime}")
    message(FATAL_ERROR "Missing Visual C++ x64 runtime: ${runtime}")
  endif()
endforeach()

# Include only files from this build, even if the runner directory has old DLLs.
set(files FrameStudio.exe)
foreach(path IN LISTS CMAKE_INSTALL_MANIFEST_FILES)
  file(RELATIVE_PATH relative "${bundle_dir}" "${path}")
  if(relative MATCHES "^(data/|[^/]+[.]dll$|native_assets[.]json$)")
    list(APPEND files "${relative}")
  endif()
endforeach()
execute_process(
  COMMAND "${CMAKE_COMMAND}" -E tar cf "${archive}" --format=zip -- ${files}
  WORKING_DIRECTORY "${bundle_dir}"
  RESULT_VARIABLE status)
if(NOT status EQUAL 0)
  message(FATAL_ERROR "Failed to package the FrameStudio release: ${status}")
endif()

file(TO_NATIVE_PATH "${archive}" archive_path)
file(TO_NATIVE_PATH "${portable_dir}/FrameStudio.exe" executable_path)
execute_process(
  COMMAND "${CMAKE_COMMAND}" -E env --unset=LIB "${compiler}"
    /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001
    /reference:System.IO.Compression.dll /reference:System.IO.Compression.FileSystem.dll
    /reference:System.Windows.Forms.dll
    "/win32icon:../runner/resources/app_icon.ico"
    "/resource:${archive_path},FrameStudio.zip" "/out:${executable_path}" Launcher.cs
  WORKING_DIRECTORY "${CMAKE_CURRENT_LIST_DIR}"
  RESULT_VARIABLE status)
file(REMOVE "${archive}")
if(NOT status EQUAL 0)
  message(FATAL_ERROR "Failed to build portable FrameStudio.exe: ${status}")
endif()
