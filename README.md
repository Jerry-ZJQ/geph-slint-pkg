The packaging scripts and tools for building MacOS and Windows version Geph-slint App installers.

Modified based on the geph official "gephgui-pkg": https://github.com/geph-official/gephgui-pkg

**How to build on your own:**

1. Ensure you have the Rust toolchain and dependencies correctly installed
   - To install Rust, visit its official site for instructions: https://rustup.rs/
   - Your should also need MSVC toolchain installed for Windows
2. Clone the entire repo recursively to your local disk:

   `git clone --recursive https://github.com/Jerry-ZJQ/geph-slint-pkg`

3. **[Optional]** Update the geph5 submodule if needed (because my release does not always use the latest version of the offical geph5 backend):

   In the cloned `\geph-slint-pkg` directory, run:

   `cd geph5`
   
   `git fetch origin`
   
   `git checkout master`
   
   `git pull origin master`

   **And be aware that the latest version of geph5 backend may not be validated with the Slint GUI, so there could be potential compatiblity issues.**
  
5. Make sure you have bash support (usually natively supported by MacOS and Linux. Windows will require to install separately)
6. Run the bash script for each OS, and read the comments in script codes for build options (like the Universal or Intel version for MacOS), e.g.:

   MacOS Apple Silicon (default): `bash build-macos-slint.bash`
   
   MacOS Apple Silicon (Intel x86_64): `ARCHS="x86_64-apple-darwin" bash build-macos-slint.bash`
   
   Windows (x86_64 as default): `bash build-windows-slint.bash`
   
   Linux Debian (x86_64 as default): `bash build-linux-deb-slint.bash`

   During build if any error which prompts missing dependencies, follow the error messages to install, and then re-run bash.
   After a successful build, you should get an installer package file in the `\geph-slint-pkg\output` folder.
