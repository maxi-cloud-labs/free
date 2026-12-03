This page documents the containerized modules.

Your **mAxI.cloud** offers more than 200 modules with a web interface. They can't all run at the same time: CPU and RAM are limited, and some modules (for example the Java-based ones, such as Stirling-PDF) need a lot of memory even when nobody uses them.

This is why some modules are either "hibernated" or "containerized". Those two capabilities are exclusive of each other.

In case of containerization, each of them runs in its own small virtual machine, which is only started when you need it:

- When you open a containerized module that isn't running, it is started, or resumed if it was suspended, exactly where you left it.
- A module that is no longer used can be suspended: it then uses neither CPU nor RAM, only some storage to keep its state.
- Your data stays on the disk of the module, whether it's running, suspended or stopped.

While the module starts, a page says that the app is starting (error 503) and reloads by itself. It usually lasts about 3 seconds, a little longer the very first time, when the module is created. You don't have to do anything: the app appears as soon as it is ready.

Containerized modules work the same way on the **mAxI.cloud** device and in the cloud version. Each one is isolated from the other modules and only talks to your **mAxI.cloud**.
