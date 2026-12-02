# Windows Firewall and Gameday Lights

Gameday Lights talks to your bulb over your home network using UDP (WiZ on port 38899, Govee
on 4001, 4002 and 4003). The first time it looks for a bulb, Windows may show a box:

> Windows Defender Firewall has blocked some features of this app

Choose **Private networks** (leave Public unticked) and click **Allow access**. No
administrator rights are needed to answer it, but you may be asked for an administrator's
password on a work or school PC.

## If you missed the box, or no bulb is found

1. Open **Windows Security > Firewall & network protection > Allow an app through firewall**.
2. Click **Change settings**, find **Python** (or **Gameday Lights**) and tick **Private**.
3. Make sure your Wi-Fi is set to a **Private network**: Settings > Network & internet > Wi-Fi >
   your network > Network profile type > **Private**. Windows blocks most local traffic on
   *Public* networks.
4. Restart the app: open Task Scheduler, right-click **Gameday Lights** and choose **End**, then
   **Run**. Or log out and back in.

`gameday-lights doctor` prints the same advice when it cannot reach a bulb.

The web page itself only listens on this computer (127.0.0.1), so it needs no firewall rule.
