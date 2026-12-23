# Easier to join, and a nudge to start your own

## Why

Someone who taps an invite link gets a sign-in page that doesn't name the club. They must find
sign-up, fill in five fields, verify, and then confirm. They came because a friend asked, so
every step loses someone we want.

## What

1. **The invite link shows the club first,** signed out too: its name, who runs it, how many people.
   Signed out, it asks for a name and an email address, nothing else.
2. **One email, one tap.** It sends the invitation we already send, and that link sets a password
   and joins. The address is proven before anyone joins. The page says the same thing whether or not
   the address has an account, so it can't be used to look people up.
   Same guards as sign-up: `FormGuard`, throttle, `DisposableEmail`, the member cap.
3. **Start your own.** After a member has written in 3 issues and owns no club, home shows one tip:
   "Got another group?" It uses the tips we have ("Got it" removes it for good), and the new club
   form starts with the same schedule as the club they know.
