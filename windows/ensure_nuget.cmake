# audioplayers_windows, permission_handler_windows, and webview_windows call
# find_program(NUGET) and, if that misses, download nuget.exe from
# https://dist.nuget.org. Some networks block that host: the filter presents
# an untrusted certificate (CMake: SEC_E_UNTRUSTED_ROOT / status 60) and an
# empty file, so the URL hash check fails and the Windows build stops.
#
# The same NuGet 6.5.0 CLI is published as the NuGet.CommandLine package on
# globalcdn.nuget.org. Provide it before the plugins are added so they skip
# the dist.nuget.org download. SHA512 is the gallery packageHash for 6.5.0.

if(NOT NUGET OR NOT EXISTS "${NUGET}")
  find_program(_CHOU_NUGET_ON_PATH NAMES nuget nuget.exe)
  if(_CHOU_NUGET_ON_PATH)
    set(NUGET "${_CHOU_NUGET_ON_PATH}" CACHE FILEPATH "nuget.exe for Windows plugins" FORCE)
  else()
    set(_chou_nuget_nupkg "${CMAKE_BINARY_DIR}/nuget.commandline.6.5.0.nupkg")
    set(_chou_nuget_dir "${CMAKE_BINARY_DIR}/nuget-cli")
    set(_chou_nuget_exe "${_chou_nuget_dir}/tools/NuGet.exe")
    if(NOT EXISTS "${_chou_nuget_exe}")
      message(STATUS "Downloading NuGet.CommandLine 6.5.0 (dist.nuget.org is not used)")
      file(DOWNLOAD
        "https://globalcdn.nuget.org/packages/nuget.commandline.6.5.0.nupkg"
        "${_chou_nuget_nupkg}"
        EXPECTED_HASH SHA512=0cc1377f83c1163a87259d6725be27fa06573819056ae810ddb07c626f869e6fdb5328ac4db588d07d3aea58a08c559106236b172f67f25a35fbfdb594b274ae
        STATUS _chou_nuget_dl
      )
      list(GET _chou_nuget_dl 0 _chou_nuget_dl_code)
      if(NOT _chou_nuget_dl_code EQUAL 0)
        list(GET _chou_nuget_dl 1 _chou_nuget_dl_msg)
        message(FATAL_ERROR "Failed to download NuGet.CommandLine 6.5.0: ${_chou_nuget_dl_msg}")
      endif()
      file(MAKE_DIRECTORY "${_chou_nuget_dir}")
      execute_process(
        COMMAND "${CMAKE_COMMAND}" -E tar xf "${_chou_nuget_nupkg}"
        WORKING_DIRECTORY "${_chou_nuget_dir}"
        RESULT_VARIABLE _chou_nuget_tar
      )
      if(NOT _chou_nuget_tar EQUAL 0 OR NOT EXISTS "${_chou_nuget_exe}")
        message(FATAL_ERROR "Failed to extract nuget.exe from NuGet.CommandLine 6.5.0")
      endif()
    endif()
    set(NUGET "${_chou_nuget_exe}" CACHE FILEPATH "nuget.exe for Windows plugins" FORCE)
  endif()
endif()

message(STATUS "Using NuGet: ${NUGET}")
