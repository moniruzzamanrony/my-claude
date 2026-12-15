# Restrict the RMS DAS file-number search API to AtMetis users (ApiAuthorizationConfig)

## Context
The frontend now only offers DAS file-number search to AtMetis users (`User.isAtmetisUser()`,
organization name `"AtMetis"`). The backend endpoint `GET DasAssignmentApi.FILE_NUMBERS_PATH`
is still open to every authenticated user (it falls through to `/api/**` `.authenticated()`).
Enforce the same rule centrally in `ApiAuthorizationConfig`, not in the controller.
Organization isn't a granted authority, so `hasAnyAuthority` / `BaseRoutes` can't express it;
use an `AuthorizationManager` on that one path instead.

## Changes (rms backend)
1. `app/rms-core/src/main/java/nl/atmetis/rms/dto/RmsUserDto.java`
   - `public static final String ATMETIS_ORGANIZATION_NAME = "AtMetis";` (doc comment).
   - `isAtmetisUser()` next to `isAdmin()`:
     `organizationDto != null && ATMETIS_ORGANIZATION_NAME.equals(organizationDto.getName())`.
2. `app/rms-server/src/main/java/nl/atmetis/rms/config/ApiAuthorizationConfig.java`
   - Right after the `BaseRoutes` loop and **before** `"/api/**".authenticated()` (first match wins):
     ```java
     authorize
         .requestMatchers(ApiProvider.DasAssignmentApi.FILE_NUMBERS_PATH)
         .access((authentication, context) ->
             new AuthorizationDecision(isAtmetisUser(authentication.get())));
     ```
   - Private helper reading the RMS user from the principal (both login types carry an `RmsUserDto`):
     ```java
     private static boolean isAtmetisUser(Authentication authentication) {
       return switch (authentication.getPrincipal()) {
         case RmsOidcUser user -> user.getRmsUserInfo().isAtmetisUser();
         case SwitchUserDetails user -> user.getRmsUserInfo().isAtmetisUser();
         default -> false;
       };
     }
     ```
     Anonymous → false → Spring sends it to the auth entry point (401/login), authenticated non-AtMetis → 403.
   - `DasAssignmentController` stays unchanged.
3. Frontend `model/user.ts`: no logic change; keep `"AtMetis"` in sync (doc comment already says it).

## Verification
- From `app/`: `./mvnw -q -pl rms-server -am spotless:apply compile`, then `spotless:check`.
- Manual: as AtMetis user `GET /api/das-assignments/file-numbers?fileNumber=546` → 200 with results;
  as another org's user (or after switching to one) → 403; other `/api/**` endpoints unaffected.
