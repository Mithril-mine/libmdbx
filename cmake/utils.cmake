# Copyright (c) 2012-2026 Леонид Юрьев aka Leonid Yuriev <leo@yuriev.ru> ###############################################
# SPDX-License-Identifier: Apache-2.0

if(CMAKE_VERSION VERSION_LESS 3.8.2)
  cmake_minimum_required(VERSION 3.0.2)
elseif(CMAKE_VERSION VERSION_LESS 3.12)
  cmake_minimum_required(VERSION 3.8.2)
else()
  cmake_minimum_required(VERSION 3.12)
endif()

cmake_policy(PUSH)
cmake_policy(VERSION ${CMAKE_MINIMUM_REQUIRED_VERSION})

macro(add_option HIVE NAME DESCRIPTION DEFAULT)
  list(APPEND ${HIVE}_BUILD_OPTIONS ${HIVE}_${NAME})
  if(NOT ${DEFAULT} STREQUAL "AUTO")
    option(${HIVE}_${NAME} "${DESCRIPTION}" ${DEFAULT})
  elseif(NOT DEFINED ${HIVE}_${NAME})
    set(${HIVE}_${NAME}_AUTO ON)
  endif()
endmacro()

macro(set_if_undefined VARNAME)
  if(NOT DEFINED "${VARNAME}")
    set("${VARNAME}" ${ARGN})
  endif()
endmacro()

macro(add_compile_flags languages)
  foreach(_lang ${languages})
    string(REPLACE ";" " " _flags "${ARGN}")
    if(CMAKE_CXX_COMPILER_LOADED AND _lang STREQUAL "CXX")
      set("${_lang}_FLAGS" "${${_lang}_FLAGS} ${_flags}")
    endif()
    if(CMAKE_C_COMPILER_LOADED AND _lang STREQUAL "C")
      set("${_lang}_FLAGS" "${${_lang}_FLAGS} ${_flags}")
    endif()
  endforeach()
  unset(_lang)
  unset(_flags)
endmacro(add_compile_flags)

macro(remove_flag varname flag)
  string(REGEX REPLACE "^(.*)( ${flag} )(.*)$" "\\1 \\3" ${varname} ${${varname}})
  string(REGEX REPLACE "^((.+ )*)(${flag})(( .+)*)$" "\\1\\4" ${varname} ${${varname}})
endmacro(remove_flag)

macro(remove_compile_flag languages flag)
  foreach(_lang ${languages})
    if(CMAKE_CXX_COMPILER_LOADED AND _lang STREQUAL "CXX")
      remove_flag(${_lang}_FLAGS ${flag})
    endif()
    if(CMAKE_C_COMPILER_LOADED AND _lang STREQUAL "C")
      remove_flag(${_lang}_FLAGS ${flag})
    endif()
  endforeach()
  unset(_lang)
endmacro(remove_compile_flag)

macro(set_source_files_compile_flags)
  foreach(file ${ARGN})
    get_filename_component(_file_ext ${file} EXT)
    set(_lang "")
    if("${_file_ext}" STREQUAL ".m")
      set(_lang OBJC)
      # CMake believes that Objective C is a flavor of C++, not C, and uses g++ compiler for .m files. LANGUAGE property
      # forces CMake to use CC for ${file}
      set_source_files_properties(${file} PROPERTIES LANGUAGE C)
    elseif("${_file_ext}" STREQUAL ".mm")
      set(_lang OBJCXX)
    endif()

    if(_lang)
      get_source_file_property(_flags ${file} COMPILE_FLAGS)
      if("${_flags}" STREQUAL "NOTFOUND")
        set(_flags "${CMAKE_${_lang}_FLAGS}")
      else()
        set(_flags "${_flags} ${CMAKE_${_lang}_FLAGS}")
      endif()
      # message(STATUS "Set (${file} ${_flags}")
      set_source_files_properties(${file} PROPERTIES COMPILE_FLAGS "${_flags}")
    endif()
  endforeach()
  unset(_file_ext)
  unset(_lang)
endmacro(set_source_files_compile_flags)

macro(semver_parse str)
  set(_semver_ok FALSE)
  set(_semver_err "")
  set(_semver_major 0)
  set(_semver_minor 0)
  set(_semver_patch 0)
  set(_semver_tweak_withdot "")
  set(_semver_tweak "")
  set(_semver_extra "")
  set(_semver_prerelease_withdash "")
  set(_semver_prerelease "")
  set(_semver_buildmetadata_withplus "")
  set(_semver_buildmetadata "")
  if("${str}" MATCHES
     "^v?(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(\\.(0|[1-9][0-9]*))?([-+]-*[0-9a-zA-Z]+.*)?$")
    set(_semver_major ${CMAKE_MATCH_1})
    set(_semver_minor ${CMAKE_MATCH_2})
    set(_semver_patch ${CMAKE_MATCH_3})
    set(_semver_tweak_withdot ${CMAKE_MATCH_4})
    set(_semver_tweak ${CMAKE_MATCH_5})
    set(_semver_extra "${CMAKE_MATCH_6}")
    if("${_semver_extra}" STREQUAL "")
      set(_semver_ok TRUE)
    elseif("${_semver_extra}" MATCHES "^([.-][a-zA-Z0-9-]+)*(\\+[^+]+)?$")
      set(_semver_prerelease_withdash "${CMAKE_MATCH_1}")
      if(NOT "${_semver_prerelease_withdash}" STREQUAL "")
        string(SUBSTRING "${_semver_prerelease_withdash}" 1 -1 _semver_prerelease)
      endif()
      set(_semver_buildmetadata_withplus "${CMAKE_MATCH_2}")
      if(NOT "${_semver_buildmetadata_withplus}" STREQUAL "")
        string(SUBSTRING "${_semver_buildmetadata_withplus}" 1 -1 _semver_buildmetadata)
      endif()
      set(_semver_ok TRUE)
    else()
      set(_semver_err
          # "Поля prerelease и/или buildmetadata (подстрока `-foo+bar` в составе `0.0.0[.0][-foo][+bar]`) не
          # соответствуют SemVer-спецификации"
          "The prerelease and/or buildmetadata fields (substring `-foo+bar` as part of `0.0.0[.0][-foo][+bar]`) do not comply with the SemVer specification"
      )
    endif()
  else()
    set(_semver_err # "Версионная отметка в целом не соответствует шаблону `0.0.0[.0][-foo][+bar]` SemVer-спецификации"
        "The version mark as a whole does not match the pattern `0.0.0[.0][-foo][+bar]` of the SemVer specification")
  endif()
endmacro(semver_parse)

function(_semver_parse_probe str expect)
  semver_parse(${str})
  if(expect AND NOT _semver_ok)
    message(FATAL_ERROR "semver_parse(${str}) expect SUCCESS, got ${_semver_ok}: ${_semver_err}")
  elseif(NOT expect AND _semver_ok)
    message(FATAL_ERROR "semver_parse(${str}) expect FAIL, got ${_semver_ok}")
  endif()
endfunction()

function(semver_parse_selfcheck)
  _semver_parse_probe("0.0.4" TRUE)
  _semver_parse_probe("v1.2.3" TRUE)
  _semver_parse_probe("10.20.30" TRUE)
  _semver_parse_probe("10.20.30.42" TRUE)
  _semver_parse_probe("1.1.2-prerelease+meta" TRUE)
  _semver_parse_probe("1.1.2+meta" TRUE)
  _semver_parse_probe("1.1.2+meta-valid" TRUE)
  _semver_parse_probe("1.0.0-alpha" TRUE)
  _semver_parse_probe("1.0.0-beta" TRUE)
  _semver_parse_probe("1.0.0-alpha.beta" TRUE)
  _semver_parse_probe("1.0.0-alpha.beta.1" TRUE)
  _semver_parse_probe("1.0.0-alpha.1" TRUE)
  _semver_parse_probe("1.0.0-alpha0.valid" TRUE)
  _semver_parse_probe("1.0.0-alpha.0valid" TRUE)
  _semver_parse_probe("1.0.0-alpha-a.b-c-somethinglong+build.1-aef.1-its-okay" TRUE)
  _semver_parse_probe("1.0.0-rc.1+build.1" TRUE)
  _semver_parse_probe("2.0.0-rc.1+build.123" TRUE)
  _semver_parse_probe("1.2.3-beta" TRUE)
  _semver_parse_probe("10.2.3-DEV-SNAPSHOT" TRUE)
  _semver_parse_probe("1.2.3-SNAPSHOT-123" TRUE)
  _semver_parse_probe("1.0.0" TRUE)
  _semver_parse_probe("2.0.0" TRUE)
  _semver_parse_probe("1.1.7" TRUE)
  _semver_parse_probe("2.0.0+build.1848" TRUE)
  _semver_parse_probe("2.0.1-alpha.1227" TRUE)
  _semver_parse_probe("1.0.0-alpha+beta" TRUE)
  _semver_parse_probe("1.2.3----RC-SNAPSHOT.12.9.1--.12+788" TRUE)
  _semver_parse_probe("1.2.3----R-S.12.9.1--.12+meta" TRUE)
  _semver_parse_probe("1.2.3----RC-SNAPSHOT.12.9.1--.12" TRUE)
  _semver_parse_probe("1.0.0+0.build.1-rc.10000aaa-kk-0.1" TRUE)
  _semver_parse_probe("99999999999999999999999.999999999999999999.99999999999999999" TRUE)
  _semver_parse_probe("v1.0.0-0A.is.legal" TRUE)

  _semver_parse_probe("1" FALSE)
  _semver_parse_probe("1.2" FALSE)
  # _semver_parse_probe("1.2.3-0123" FALSE) _semver_parse_probe("1.2.3-0123.0123" FALSE)
  _semver_parse_probe("1.1.2+.123" FALSE)
  _semver_parse_probe("+invalid" FALSE)
  _semver_parse_probe("-invalid" FALSE)
  _semver_parse_probe("-invalid+invalid" FALSE)
  _semver_parse_probe("-invalid.01" FALSE)
  _semver_parse_probe("alpha" FALSE)
  _semver_parse_probe("alpha.beta" FALSE)
  _semver_parse_probe("alpha.beta.1" FALSE)
  _semver_parse_probe("alpha.1" FALSE)
  _semver_parse_probe("alpha+beta" FALSE)
  _semver_parse_probe("alpha_beta" FALSE)
  _semver_parse_probe("alpha." FALSE)
  _semver_parse_probe("alpha.." FALSE)
  _semver_parse_probe("beta" FALSE)
  _semver_parse_probe("1.0.0-alpha_beta" FALSE)
  _semver_parse_probe("-alpha." FALSE)
  _semver_parse_probe("1.0.0-alpha.." FALSE)
  _semver_parse_probe("1.0.0-alpha..1" FALSE)
  _semver_parse_probe("1.0.0-alpha...1" FALSE)
  _semver_parse_probe("1.0.0-alpha....1" FALSE)
  _semver_parse_probe("1.0.0-alpha.....1" FALSE)
  _semver_parse_probe("1.0.0-alpha......1" FALSE)
  _semver_parse_probe("1.0.0-alpha.......1" FALSE)
  _semver_parse_probe("01.1.1" FALSE)
  _semver_parse_probe("1.01.1" FALSE)
  _semver_parse_probe("1.1.01" FALSE)
  _semver_parse_probe("1.2" FALSE)
  _semver_parse_probe("1.2.3.DEV" FALSE)
  _semver_parse_probe("1.2-SNAPSHOT" FALSE)
  _semver_parse_probe("1.2.31.2.3----RC-SNAPSHOT.12.09.1--..12+788" FALSE)
  _semver_parse_probe("1.2-RC-SNAPSHOT" FALSE)
  _semver_parse_probe("-1.0.3-gamma+b7718" FALSE)
  _semver_parse_probe("+justmeta" FALSE)
  _semver_parse_probe("9.8.7+meta+meta" FALSE)
  _semver_parse_probe("9.8.7-whatever+meta+meta" FALSE)
  _semver_parse_probe(
    "99999999999999999999999.999999999999999999.99999999999999999----RC-SNAPSHOT.12.09.1--------------------------------..12"
    FALSE)
endfunction()

macro(semver_provide name source_root_directory build_directory_for_json_output build_metadata parent_scope)
  set(_semver "")
  set(_git_describe "")
  set(_git_timestamp "")
  set(_git_tree "")
  set(_git_commit "")
  set(_version_from "")

  if(EXISTS "${source_root_directory}/VERSION.json")
    set(_version_from "${source_root_directory}/VERSION.json")

    if(CMAKE_VERSION VERSION_LESS 3.19)
      message(FATAL_ERROR # "Требуется CMake версии >= 3.19 для чтения VERSION.json"
                          "Requires CMake version >= 3.19 to parse VERSION.json")
    endif()
    file(
      STRINGS "${_version_from}" _versioninfo_json NEWLINE_CONSUME
      LIMIT_COUNT 9
      LIMIT_INPUT 999
      ENCODING UTF-8)
    string(JSON _git_describe GET ${_versioninfo_json} git_describe)
    string(JSON _git_timestamp GET "${_versioninfo_json}" "git_timestamp")
    string(JSON _git_tree GET "${_versioninfo_json}" "git_tree")
    string(JSON _git_commit GET "${_versioninfo_json}" "git_commit")
    string(JSON _semver GET "${_versioninfo_json}" "semver")
    unset(_json_object)
    if(NOT _semver)
      message(FATAL_ERROR "Unable to retrieve ${name} version from \"${_version_from}\" file.")
    endif()
    semver_parse("${_semver}")
    if(NOT _semver_ok)
      message(FATAL_ERROR "SemVer `${_semver}` from ${_version_from}: ${_semver_err}")
    endif()
  else()
    message(FATAL_ERROR # "Отсутствует `VERSION.json` с информацией о версии"
                        "The `VERSION.json` with version information is missing")
  endif()

  if(NOT _git_describe
     OR NOT _git_timestamp
     OR NOT _git_tree
     OR NOT _git_commit
     OR "${_semver_major}" STREQUAL ""
     OR "${_semver_minor}" STREQUAL ""
     OR "${_semver_patch}" STREQUAL "")
    message(ERROR "Unable to retrieve ${name} version from ${_version_from}.")
  endif()

  set(_semver "${_semver_major}.${_semver_minor}.${_semver_patch}")
  if("${_semver_tweak}" STREQUAL "")
    set(_semver_tweak 0)
  elseif(_semver_tweak GREATER 0)
    string(APPEND _semver ".${_semver_tweak}")
  endif()
  if(NOT "${_semver_prerelease}" STREQUAL "")
    string(APPEND _semver "-${_semver_prerelease}")
  endif()
  if(_git_is_dirty)
    string(APPEND _semver "-DIRTY")
  endif()

  set(_semver_complete "${_semver}")
  if(NOT "${build_metadata}" STREQUAL "")
    string(APPEND _semver_complete "+${build_metadata}")
  endif()

  set(${name}_VERSION "${_semver_complete}")
  set(${name}_VERSION_PURE "${_semver}")
  set(${name}_VERSION_MAJOR ${_semver_major})
  set(${name}_VERSION_MINOR ${_semver_minor})
  set(${name}_VERSION_PATCH ${_semver_patch})
  set(${name}_VERSION_TWEAK ${_semver_tweak})
  set(${name}_VERSION_PRERELEASE "${_semver_prerelease}")
  set(${name}_GIT_DESCRIBE "${_git_describe}")
  set(${name}_GIT_TIMESTAMP "${_git_timestamp}")
  set(${name}_GIT_TREE "${_git_tree}")
  set(${name}_GIT_COMMIT "${_git_commit}")

  if(${parent_scope})
    set(${name}_VERSION
        "${_semver_complete}"
        PARENT_SCOPE)
    set(${name}_VERSION_PURE
        "${_semver}"
        PARENT_SCOPE)
    set(${name}_VERSION_MAJOR
        ${_semver_major}
        PARENT_SCOPE)
    set(${name}_VERSION_MINOR
        ${_semver_minor}
        PARENT_SCOPE)
    set(${name}_VERSION_PATCH
        ${_semver_patch}
        PARENT_SCOPE)
    set(${name}_VERSION_TWEAK
        "${_semver_tweak}"
        PARENT_SCOPE)
    set(${name}_VERSION_PRERELEASE
        "${_semver_prerelease}"
        PARENT_SCOPE)
    set(${name}_GIT_DESCRIBE
        "${_git_describe}"
        PARENT_SCOPE)
    set(${name}_GIT_TIMESTAMP
        "${_git_timestamp}"
        PARENT_SCOPE)
    set(${name}_GIT_TREE
        "${_git_tree}"
        PARENT_SCOPE)
    set(${name}_GIT_COMMIT
        "${_git_commit}"
        PARENT_SCOPE)
  endif()

endmacro(semver_provide)

cmake_policy(POP)

# Scales the explicitly set TIMEOUT properties of all already-registered tests
# of the current directory: by the platform/configuration factor, and
# additionally by the valgrind/memcheck factor when the memcheck runs are
# enabled. Call it at the end of every CMakeLists.txt that registers tests -
# the per-directory calls keep the directory-scoped tests visible, and cover
# the ones registered directly (the smoke chains, the tools, the examples)
# which bypass the add_gtest()/add_ut() manifest resolution (the
# helpers scale their results themselves at registration time). Each applied
# factor leaves its mark (MDBX_TIMEOUT_SCALED, MDBX_TIMEOUT_SCALED4MEMCHECK)
# on the test, so repeated calls never double-apply.
#
# The platform/configuration factor MDBX_TEST_TIMEOUT_SCALE lifts the per-test
# budgets for the setups whose runners are systematically slower than the
# reference x86-64 Linux configuration: the manifest
# (tests/test-timeouts.cmake) and the explicit smoke/examples values are
# calibrated for that reference ("~3x the runtime in the slowest
# configuration", see tests/AGENTS.md, "Test timeouts"). The factors compose
# multiplicatively (the macOS runners are ARM64 and their hosted storage
# crawls under load, the Debug builds slow every scenario down by several
# times). The factor is computed when the platform and the build type are
# already settled - so an override must be set beforehand,
# e.g. `-DMDBX_TEST_TIMEOUT_SCALE=4`.
#
# mdbx_test_timeout_scale_factor() resolves the factor once for both of its
# consumers: the directory-wide CTest TIMEOUT lift below and the
# MDBX_TEST_TIMEOUT_SCALE environment exported to the gtest/extra test
# processes (which scale their in-test wall-clock budgets by it, in the same
# way the CTest TIMEOUTs are scaled - the two mechanisms are one scheme and
# must not double-count).
function(mdbx_test_timeout_scale_factor out_var)
  if(NOT DEFINED MDBX_TEST_TIMEOUT_SCALE)
    set(${out_var} 1)
    if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64|armv[67]l?)$")
      math(EXPR ${out_var} "${${out_var}} * 2")
    endif()
    if(CMAKE_SYSTEM_NAME STREQUAL "Darwin")
      math(EXPR ${out_var} "${${out_var}} * 2")
    endif()
    if(CMAKE_BUILD_TYPE_UPPERCASE STREQUAL "DEBUG")
      math(EXPR ${out_var} "${${out_var}} * 2")
    endif()
  else()
    set(${out_var} ${MDBX_TEST_TIMEOUT_SCALE})
  endif()
  set(${out_var} ${${out_var}} PARENT_SCOPE)
endfunction()

function(mdbx_scale_dir_test_timeouts)
  mdbx_test_timeout_scale_factor(MDBX_TEST_TIMEOUT_SCALE)
  get_property(mdbx_scale_timeouts_tests DIRECTORY PROPERTY TESTS)
  foreach(mdbx_scale_timeouts_name IN LISTS mdbx_scale_timeouts_tests)
    get_property(mdbx_scale_timeouts_current TEST ${mdbx_scale_timeouts_name} PROPERTY TIMEOUT)
    if(mdbx_scale_timeouts_current)
      set(mdbx_scale_timeouts_scaled "${mdbx_scale_timeouts_current}")
      get_property(mdbx_scale_timeouts_marked TEST ${mdbx_scale_timeouts_name} PROPERTY MDBX_TIMEOUT_SCALED)
      if(NOT mdbx_scale_timeouts_marked)
        math(EXPR mdbx_scale_timeouts_scaled "${mdbx_scale_timeouts_scaled} * ${MDBX_TEST_TIMEOUT_SCALE}")
        set_tests_properties(${mdbx_scale_timeouts_name} PROPERTIES TIMEOUT ${mdbx_scale_timeouts_scaled}
                                                                    MDBX_TIMEOUT_SCALED TRUE)
      endif()
      if(MEMORYCHECK_COMMAND
         OR CMAKE_MEMORYCHECK_COMMAND
         OR ENABLE_MEMCHECK)
        get_property(mdbx_scale_timeouts_marked TEST ${mdbx_scale_timeouts_name} PROPERTY MDBX_TIMEOUT_SCALED4MEMCHECK)
        if(NOT mdbx_scale_timeouts_marked)
          math(EXPR mdbx_scale_timeouts_scaled "${mdbx_scale_timeouts_scaled} * 42")
          set_tests_properties(${mdbx_scale_timeouts_name} PROPERTIES TIMEOUT ${mdbx_scale_timeouts_scaled}
                                                                      MDBX_TIMEOUT_SCALED4MEMCHECK TRUE)
        endif()
      endif()
    endif()
  endforeach()
endfunction()

# The in-test soft budget of a heavy or long-running unit (tests/AGENTS.md,
# "Test timeouts", "Runtime budget and timeouts"): the RUNTIME_LIMIT guards
# (`MDBX_TST_TIMEOUT_SKIP()` and the explicit `MDBX_GTEST_IS_EXECUTION_TIMEOUT()`
# shape) spend a share of the unit's own scaled ctest TIMEOUT (3/4), not the
# shared cell budget, and a guard without a configured limit is a dead letter.
# This is the single derivation of that share (issue
# https://github.com/Mithril-mine/libmdbx-devel/issues/1065): the export goes
# into the test's ENVIRONMENT, so it must happen in the test's registering
# directory (the CMake test properties are directory-scoped) and after the
# mdbx_scale_dir_test_timeouts() call of the same file - the share derives
# from the final (scaled) TIMEOUT, and the soft budget then follows the same
# growth as the hard timeout it backs. APPENDing to ENVIRONMENT keeps the
# entries the registration placed there first (the ASAN options, the timeout
# scale, MDBX_TST_UNIT_NAME, the probe knobs) - the chain contract of
# add_gtest_unit(): a (re)definition of ENVIRONMENT must not replace it. A
# test absent from the directory (a guarded registration leaves its entry
# absent) has nothing to configure; a registered test without a TIMEOUT
# cannot yield a limit and fails the configure.
function(mdbx_set_gtest_runtime_limit mdbx_runtime_limit_name)
  if(NOT TEST ${mdbx_runtime_limit_name})
    return()
  endif()
  get_property(mdbx_runtime_limit_timeout TEST ${mdbx_runtime_limit_name}
               PROPERTY TIMEOUT)
  if(NOT mdbx_runtime_limit_timeout)
    message(FATAL_ERROR "mdbx_set_gtest_runtime_limit(${mdbx_runtime_limit_name}): the test"
              " has no ctest TIMEOUT - its GTEST_RUNTIME_LIMIT cannot be derived")
  endif()
  math(EXPR mdbx_runtime_limit_share "(3 * ${mdbx_runtime_limit_timeout}) / 4")
  set_property(TEST ${mdbx_runtime_limit_name} APPEND PROPERTY
    ENVIRONMENT "GTEST_RUNTIME_LIMIT=${mdbx_runtime_limit_share}")
endfunction()
