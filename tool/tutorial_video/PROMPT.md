# The prompt for a new video

Copy everything inside the box, add the topic on the "Topic" line, and give it to Claude Code in the
Cave POS repository. The same text is in the web console under Admin > Platform settings.

```
Make a new Cave tutorial video.

Topic: [add the topic or title here. If it is empty, use the first "Next" row of tool/tutorial_video/VIDEOS.md]

Work in the Cave POS repository (pos.cave.technology), in tool/tutorial_video. Read STYLE.md, README.md, CHANNEL.md and VIDEOS.md first, then follow them exactly. Do not change lib/ or STYLE.md for one video.

1. Choose the topic and the title. A title I give is used as written if it follows the pattern "<Product> Tutorial: <what you get>" (70 characters or fewer); otherwise improve it and tell me. English, unless I say Arabic.
2. Write the steps (one action each, 3 to 5) and the narration (one sentence per line, 28 words or fewer).
3. Write the Flutter frames test (tool_screens/tutorial_<slug>_test.dart): real app screens, the demo shop only, every screenshot named.
4. Copy videos/customer_display to videos/<slug>. Change spec.py and scenes.py; reuse lib/ and the common scenes.
5. Build with: python build.py <slug>. Look at stills of every scene. Fix everything lint reports until it prints "All style rules pass."
6. Put the finished kit in ~/Desktop/Cave POS tutorials/<NN> <slug>/ and send me the video, the thumbnail and the upload notes.
7. In VIDEOS.md set the row to Made, and keep at least five Next rows (add new ideas that fit the playlists).
8. Commit and push. Deploy nothing.

Rules that matter most: never state a price, a plan name or a limit (point to the live plans); never show real shop or customer data; never promise what the app does not do today; check every fact against the live app and the website; in Arabic use the Arabic names (كهف، نقطة مبيع كهف، متاجر كهف).
When you finish, list the facts I should check before publishing.
```
