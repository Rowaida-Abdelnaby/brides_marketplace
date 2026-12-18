# Database Schema (Cloud Firestore)

## users/{uid}   (uid = Firebase Auth uid)
| field     | type      | notes                    |
|-----------|-----------|--------------------------|
| name      | string    |                          |
| email     | string    |                          |
| role      | string    | `bride` or `provider`    |
| phone     | string?   | Egyptian mobile 01XXXXXXXXX |
| createdAt | timestamp | server time              |

## providers/{uid}   (same id as the provider's user)
| field     | type      | notes                          |
|-----------|-----------|--------------------------------|
| userId    | string    | = document id                  |
| name      | string    |                                |
| category  | string?   | `makeup` or `photography`      |
| city      | string?   |                                |
| bio       | string    |                                |
| photoUrl  | string?   |                                |
| rating    | number    | 0 - 5                          |
| phone     | string?   |                                |
| lat, lng  | number?   | for the map                    |
| createdAt | timestamp |                                |

### providers/{uid}/packages/{packageId}
| field       | type   |
|-------------|--------|
| title       | string |
| price       | number (EGP) |
| description | string |

## bookings/{bookingId}
| field        | type      | notes                                  |
|--------------|-----------|----------------------------------------|
| brideId      | string    | users uid of the bride                 |
| providerId   | string    | providers id                           |
| packageId    | string    |                                        |
| packageTitle | string    | copied at booking time                 |
| price        | number    | copied at booking time                 |
| date         | timestamp | wedding/service date                   |
| status       | string    | `pending` / `accepted` / `rejected`    |
| createdAt    | timestamp |                                        |

## Relations
users 1 --- 0..1 providers (role = provider)
providers 1 --- * packages
users(bride) 1 --- * bookings * --- 1 providers

## Rules summary
- User reads/writes only their own `users` doc.
- Any logged-in user can read providers + packages; only the owner edits them.
- Bride creates a booking (status pending). Bride and provider can read it. Only the provider changes status.

## Deploy
    firebase deploy --only firestore:rules,firestore:indexes
(or paste firestore.rules in Console -> Rules, and create the index when Firestore shows the error link)
