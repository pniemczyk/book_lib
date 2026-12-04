# Development image: docker compose runs the app in the development environment (D-18).
FROM ruby:4.0.10-slim

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential libpq-dev libyaml-dev curl git && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /rails

COPY Gemfile Gemfile.lock ./
RUN bundle install

COPY . .
RUN bin/rails tailwindcss:build

EXPOSE 3000
CMD ["bin/rails", "server", "-b", "0.0.0.0"]
