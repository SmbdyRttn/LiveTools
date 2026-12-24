#lang scheme/base

(require scheme/contract
         json)
(require "../private/hashmap.scm")

(provide (struct-out chat-message)
         (contract-out [chat-message->jsexpr (-> chat-message? jsexpr?)]))

(define-struct chat-message
  (platform
   id
   timestamp
   username
   color
   badges
   content
   emotes)
  #:transparent)


(define (chat-message->jsexpr obj)
  (hasheq 'platform (chat-message-platform obj)
          'id (chat-message-id obj)
          'timestamp (chat-message-timestamp obj)
          'username (chat-message-username obj)
          'color (chat-message-color obj)
          'badges (chat-message-badges obj)
          'content (chat-message-content obj)
          'emotes (chat-message-emotes obj))) 