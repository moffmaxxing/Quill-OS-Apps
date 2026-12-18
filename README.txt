QUILL OS APPS
=============
A selection of apps written in the Quill language, ready to install on Quill OS.
Each app is a single .q file. Download the file, install it into Quill OS, and it appears in your Apps list.


APPS
----
  adventure.q       Adventure       An original quest game: 20 screens, three castles with locked gates, keys, a sword,
                                    a bridge, a magnet, dragons, a thieving bat and the chalice. Carry the chalice into
                                    the Gold Castle hall to win.
  checkers.q        Checkers        English draughts with compulsory captures, multi-jumps and kings. Play the engine
                                    (Easy / Normal / Hard / Master) or a friend.
  minesweeper.q     Minesweeper     The classic mine-clearing puzzle.
  spaceinvaders.q   Space Invaders  A classic arcade shooter.
  tetris.q          Tetris          Falling-block puzzle with an endless mode and a 25-line mode. Best scores are saved
                                    in your home folder.


INSTALLING AN APP
-----------------
You need Quill OS 5.4 or newer (quillos.dev).

  1. Download the .q file you want (open it on GitHub, then use "Download raw file"), or clone this repository.
  2. Start Quill OS and sign in.
  3. Install the file in either of these ways:
       * Installer app:  type  Installer,  choose Browse..., pick the .q file (or type its path and press Enter).
       * Terminal:       install C:\path\to\app.q
  4. Start the app by typing its name in the Terminal, or open it from the Apps list (type  Apps).

Installed apps can be removed in the Installer app or with  uninstall <name>.


CONTROLS AND TIPS
-----------------
  * F12 closes the current app and returns you to what you were doing.
  * Type  Shortcuts  in the Terminal for all key shortcuts.
  * Some games need a minimum window size (Adventure needs at least 82 x 32). Type  fullscreen  (or  fs)  in
    Quill OS for more room, and  window  (or  win)  to go back.
  * Games follow the system Volume / Mute settings (Volume, Mute).


WRITING YOUR OWN APP
--------------------
An app is one Quill file with a few comment lines at the top, for example:

    # name: My App
    # icon: M
    # version: 1.0
    # group: GAMES

Quill OS comes with APP_GUIDE.txt, which describes the header, the draw and event functions, sound, sprites, 3D models
and everything else available to apps. Pull requests with new apps are welcome.


NOTES
-----
  * These apps run only inside Quill OS. They are not stand-alone programs.
  * Quill is an interpreter, so very heavy apps are slow; a single app call is stopped after 3 seconds.

Quill OS: https://quillos.dev
