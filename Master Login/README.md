# Master Login

Logs in to the FTTH portal with a free account from `[RPA_Statistics].[dbo].[MasterLogin_Accounts]`. It then keeps the token alive forever: the token goes to an Orchestrator asset, and every login or refresh writes a heartbeat. The login logic is the same as Speed Optimization's (Solve Captcha → `/signin` → OTP from `otp_resolve` → `/authotp` → `changePassFlage`, then `/refresh`). Package versions are identical to Speed Optimization's.

## Files
| File | Purpose |
|---|---|
| `Main.xaml` | Account loop, token and heartbeat assets, 9-minute refresh loop, Orchestrator Stop handling, account release on error or stop |
| `Login_Account.xaml` | One account: captcha + sign-in (captcha retries are not counted), OTP trials, authotp. Returns `success` / `password expired` / `otp trials finished` |
| `Refresh_Token.xaml` | `GET /refresh`, up to `refreshMaxAttempts` tries |
| `Release_Account.xaml` | Sets `in use → free` only if this job still holds the row (`locked_by` matches) |
| `Solve Captcha.xaml` | Copied unchanged from Speed Optimization |
| `Database/MasterLogin_Accounts.sql` | Table and seed rows |

## Flow
1. Take a free account atomically (`UPDATE … WITH (UPDLOCK, READPAST) … OUTPUT`). The status becomes `in use`, and `locked_by` = `Master Login | <machine> | <job start>`.
2. Log in:
   - Sign-in rejected (captcha or credentials): retry the captcha, up to `signInMaxAttempts`. These attempts are not OTP trials. If every attempt fails, the job throws and the account is released.
   - Sign-in OK: this counts as one OTP trial. Poll `otp_resolve` for `otpWaitMinutes`. After `otpMaxTrials` trials with no OTP, set the account to `otp trials finished` and take the next free account.
   - `changePassFlage` ≠ False: set the account to `password expired`, send the existing "password reset" email, and take the next free account.
   - Success: save the token to the `tokenAssetName` asset and the time to the `heartbeatAssetName` asset.
3. No free account left: throw an error that lists every account by status.
4. Every `refreshIntervalMinutes` (9): refresh, then save the token and heartbeat. If the refresh fails, log in again with the same account. If that login is blocked, move to the next free account. If it throws, release the account and fail.
5. Orchestrator **Stop** is checked every `stopCheckSeconds`. On Stop, the job releases its account and ends. On any exception, the Catch releases the account before rethrowing. A *Kill* cannot run cleanup, so the monitor releases the account in that case.

## Orchestrator setup
- Text asset **`MasterLogin_Token`** and Text asset **`MasterLogin_Heartbeat`**. Create both with any initial value, e.g. `2000-01-01 00:00:00` for the heartbeat.
- One **Credential** asset per account, named exactly like `account_name` in the table. Most already exist; check `Bitstream_Account_Ibrahim`, `Bitstream_Account_Mahmoud`, `BitstreamHana`, `BitstreamHesham`, `BitstreamRamy` and `Salman_FTTH_portal`.
- The process name must match `masterLoginReleaseName` in the monitor's config (default `Master Login`).
- This is a **foreground** process (`requiresUserInteraction: true`) because Solve Captcha uses the browser and clipboard. Because it runs forever, it occupies its robot's session. Give it a robot or machine that does not also need to run Speed Optimization.
- No time trigger is needed. Start it once; after that, the monitor restarts it.
