--- Called after extraction to compile Chez Scheme from source.
--- @param ctx {rootPath: string}  (rootPath is the installation root path)
function PLUGIN:PostInstall(ctx)
    local os_type = RUNTIME.osType

    -- Windows uses the .exe installer, not source compilation
    if os_type == "windows" then
        print("Windows installation requires the ChezScheme.exe installer from GitHub releases")
        print("Please download and run it manually from:")
        print("https://github.com/cisco/ChezScheme/releases")
        return
    end

    local root_path = ctx.rootPath

    -- The tarball extracts with contents at root level (no top-level directory to strip)
    -- We need to run configure and make install
    print("Compiling Chez Scheme from source...")

    -- Configure with install prefix.
    --
    -- CFLAGS+= appends to configure's default CFLAGS (and to the CC_FOR_BUILD
    -- derived from them that compiles the bundled zuo build tool). Chez Scheme
    -- 10.0.0 and 10.1.0 bundle a zuo whose `zuo_signal_received()` handler is
    -- declared without parameters. GCC 15 defaults to C23, where `()` means
    -- `(void)`, so assigning it to `sa_handler` is an incompatible-pointer-types
    -- error. Upstream fixed it in 10.2.0; the flag turns the error back into the
    -- warning older compilers gave and is harmless for newer versions.
    --
    -- --disable-x11 skips the X11 clipboard support of the expeditor, which
    -- otherwise needs the X11 headers (libx11-dev) that most machines lack.
    local configure_cmd = "cd "
        .. root_path
        .. " && ./configure --installprefix="
        .. root_path
        .. " --disable-x11 CFLAGS+=-Wno-incompatible-pointer-types"
    print("Running: " .. configure_cmd)
    local result = os.execute(configure_cmd)
    if result ~= 0 and result ~= true then
        error("Configure failed")
    end

    -- Build
    local make_cmd = "cd " .. root_path .. " && make"
    print("Running: make")
    result = os.execute(make_cmd)
    if result ~= 0 and result ~= true then
        error("Make failed")
    end

    -- Install to the prefix directory
    local install_cmd = "cd " .. root_path .. " && make install"
    print("Running: make install")
    result = os.execute(install_cmd)
    if result ~= 0 and result ~= true then
        error("Make install failed")
    end

    -- Clean up build artifacts to save space (optional)
    os.execute(
        "cd "
            .. root_path
            .. " && rm -rf boot c examples mats s unicode workarea Makefile configure LOG NOTICE 2>/dev/null"
    )

    print("Chez Scheme compilation complete!")
end
